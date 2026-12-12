#!/usr/bin/env bash
set -euo pipefail

RESOURCE_GROUP="$(terraform output -raw resource_group_name)"
OUTPUT="${1:-reports/policy-compliance.md}"
TMP="$(mktemp)"

cleanup() {
  rm -f "$TMP"
}
trap cleanup EXIT

mkdir -p "$(dirname "$OUTPUT")"

az policy state list \
  --resource-group "$RESOURCE_GROUP" \
  --filter "ComplianceState eq 'NonCompliant'" \
  --query "[].{resource:resourceId,policy:policyDefinitionReferenceId,action:policyDefinitionAction,definition:policyDefinitionName}" \
  -o tsv | sort -u > "$TMP"

{
  echo "# Policy compliance report"
  echo
  echo "- Generated: \`$(date -u +%Y-%m-%dT%H:%M:%SZ)\`"
  echo "- Resource group: \`$RESOURCE_GROUP\`"
  echo
  if [[ -s "$TMP" ]]; then
    echo "| Resource | Policy | Action | Definition ID |"
    echo "|---|---|---|---|"
    while IFS=$'\t' read -r resource policy action definition; do
      echo "| \`$resource\` | $policy | $action | $definition |"
    done < "$TMP"
    echo
    echo "Open Azure Policy -> Compliance for remediation guidance."
  else
    echo "No non-compliant policy states found."
  fi
} > "$OUTPUT"

echo "Wrote $OUTPUT"
