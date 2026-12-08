#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

pass() {
  echo "PASS: $*"
}

APP_PRINCIPAL="$(terraform output -raw app_identity_principal_id)"
DEPLOYER_ID="$(terraform output -raw deployer_object_id)"
CONTAINER_ID="$(terraform output -raw storage_container_id)"
KV_ID="$(terraform output -raw key_vault_id)"

role_count() {
  local assignee="$1"
  local scope="$2"
  local role="$3"

  az role assignment list \
    --assignee "$assignee" \
    --scope "$scope" \
    --query "length([?roleDefinitionName=='$role'])" \
    -o tsv
}

if [[ "$(role_count "$APP_PRINCIPAL" "$CONTAINER_ID" "Storage Blob Data Contributor")" == "0" ]]; then
  fail "application identity is missing Storage Blob Data Contributor on the container"
fi
pass "application identity has Storage Blob Data Contributor on the container"

if [[ "$(role_count "$APP_PRINCIPAL" "$KV_ID" "Key Vault Secrets User")" == "0" ]]; then
  fail "application identity is missing Key Vault Secrets User on the vault"
fi
pass "application identity has Key Vault Secrets User on the vault"

if [[ "$(role_count "$DEPLOYER_ID" "$KV_ID" "Key Vault Secrets Officer")" == "0" ]]; then
  fail "deployer is missing Key Vault Secrets Officer on the vault"
fi
pass "deployer has Key Vault Secrets Officer on the vault"

BROAD_ROLES="$(az role assignment list \
  --assignee "$APP_PRINCIPAL" \
  --all \
  --query "[?roleDefinitionName=='Owner' || roleDefinitionName=='Contributor' || roleDefinitionName=='User Access Administrator'].id" \
  -o tsv)"

if [[ -n "$BROAD_ROLES" ]]; then
  fail "application identity has broad roles: $BROAD_ROLES"
fi
pass "application identity has no Owner, Contributor or User Access Administrator role"

echo "All IAM role assignment checks passed."
