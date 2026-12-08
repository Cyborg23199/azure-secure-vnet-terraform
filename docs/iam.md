# IAM Model and Access Tests

This document describes the role model and the access tests for the lab.

## Role Model

The model follows least privilege: the application gets only data-plane access
to its own resources, while the deployer gets only the roles needed to
provision them.

| Principal | Role | Scope | Why |
|---|---|---|---|
| Terraform deployer | `Key Vault Secrets Officer` | Key Vault | Create and update the sample secret |
| Application identity | `Storage Blob Data Contributor` | Blob container | Read/write blobs in `secure-app-data` |
| Application identity | `Key Vault Secrets User` | Key Vault | Read secret values |
| Human operator | `Owner` / `Contributor` | Subscription | Provisioning only; not used by the application |

The application identity has **no** `Owner`, `Contributor` or
`User Access Administrator` role. It cannot create resources or change role
assignments.

`Key Vault Secrets Officer` is a superset of `Secrets User`. The deployer gets
Officer because it manages the secret; the application gets only User.

The Storage role is scoped to the single container. It does not grant
subscription, resource-group or storage-account-level management. The Key Vault
role is scoped to the vault; in this project the vault contains one secret.

## Tests

### 1. Verify role assignments

Run from the project root after `terraform apply`:

```bash
./scripts/iam/verify-role-assignments.sh
```

The script checks that:

- the application identity has `Storage Blob Data Contributor` on the
  container,
- the application identity has `Key Vault Secrets User` on the vault,
- the deployer has `Key Vault Secrets Officer` on the vault,
- the application identity has no `Owner`, `Contributor` or
  `User Access Administrator` assignment.

### 2. Test application access from the private VM

On the laptop, read the values:

```bash
terraform output -raw app_identity_client_id
terraform output -raw storage_account_name
terraform output -raw storage_container_name
terraform output -raw key_vault_name
```

Copy `scripts/iam/private-vm-access-test.py` to the private VM (for example
through the Bastion clipboard) and run it with those values:

```bash
python3 /tmp/private-vm-access-test.py \
  --client-id "<client-id>" \
  --storage-account "<storage-name>" \
  --container "secure-app-data" \
  --key-vault "<key-vault-name>"
```

The script checks:

| Test | Expected |
|---|---|
| List blobs in the container | `200` |
| Upload and delete a test blob | `201` / `202` |
| Read `app-db-connection-string` from Key Vault | `200` |
| Delete a Key Vault secret | `403` |

The Key Vault delete check proves that the application cannot manage secrets.
Control-plane denial is verified by `verify-role-assignments.sh`: the private VM
has no Internet egress to `management.azure.com`.

### 3. Test that Storage is not public

From the laptop:

```bash
curl -v --connect-timeout 5 \
  "https://$(terraform output -raw storage_account_name).blob.core.windows.net/secure-app-data?restype=container&comp=list"
```

The connection should fail or time out because Storage has
`public_network_access_enabled = false`.

## Notes

- `Storage Blob Data Contributor` is a data-plane role. It does not grant
  management of the Storage Account, but it does allow blob operations in the
  container.
- If the vault later contains secrets for multiple applications, use separate
  vaults per application or environment. `Secrets User` at vault scope can read
  every secret in that vault.
- The scripts are read-only except for the temporary test blob and the denied
  secret-delete attempt.
