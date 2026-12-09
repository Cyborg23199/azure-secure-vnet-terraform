# Security Design

This document describes the security controls implemented by this repository
and how to verify them.

## Scope

The project deploys:

- a segmented VNet with DMZ, private application and Private Endpoint subnets,
- two Ubuntu VMs and Azure Bastion,
- a private-only Storage Account and a Key Vault,
- a user-assigned managed identity for the application.

It does not deploy an application or a database. The private VM is a placeholder
for a future workload; the Key Vault secret is a sample.

## Access Model

Terraform uses the Azure ARM control plane and the deployer's Entra ID identity.
The application uses its user-assigned managed identity. Storage data-plane
access is private-only and Entra ID-based; Key Vault uses RBAC. NSGs and Private
Endpoints control network reachability.

## Identity and RBAC

`identity.tf` creates a user-assigned managed identity. It is attached to the
private application VM.

| Principal | Role | Scope | Purpose |
|---|---|---|---|
| Terraform deployer | `Key Vault Secrets Officer` | Key Vault | Create and update the sample secret |
| Application identity | `Storage Blob Data Contributor` | Blob container | Read and write blobs |
| Application identity | `Key Vault Secrets User` | Key Vault | Read secret values |
| Human operator | `Owner` / `Contributor` | Subscription | Provisioning only |

`Key Vault Secrets Officer` is a superset of `Secrets User`, but the
application only receives `Secrets User` so it cannot create, update or delete
secrets.

Access tests and least-privilege notes: [`docs/iam.md`](iam.md).

## Private Endpoints and DNS

Private Endpoints give the Storage Account and Key Vault private IP addresses in
the VNet:

1. A Private Endpoint is a managed network interface in
   `snet-private-endpoints-01`.
2. `private_service_connection` connects it to a service subresource:
   - Storage: `blob`
   - Key Vault: `vault`
3. The endpoint registers an A record in a Private DNS zone.
4. The zone is linked to the VNet.
5. The application resolves the service FQDN to the private IP and sends
   traffic over the Azure backbone.

The Private DNS zone names are defined by Azure Private Link:

| Service | Zone |
|---|---|
| Blob Storage | `privatelink.blob.core.windows.net` |
| Key Vault | `privatelink.vaultcore.azure.net` |

The Private Endpoint subnet has no NSG in the current design. Access is
controlled by the application subnet NSG, the Private Endpoint approval and the
PaaS RBAC/firewall.

## Storage

The Storage Account is private-only:

- `shared_access_key_enabled = false`
- `allow_nested_items_to_be_public = false`
- `public_network_access_enabled = false`
- TLS 1.2 and HTTPS-only
- blob versioning, blob soft delete and container soft delete
- Private Endpoint for the application

Terraform manages the account and container through ARM. The application uses
Entra ID and the Private Endpoint for blob data. Terraform does not manage blobs
in the current setup.

## Key Vault

Key Vault uses Azure RBAC instead of access policies:

- `rbac_authorization_enabled = true`
- soft delete and purge protection
- firewall default deny, with the Terraform deployer IP allow-listed
- Private Endpoint for the application
- `Key Vault Secrets Officer` for the deployer
- `Key Vault Secrets User` for the application identity

Terraform needs the Key Vault data plane to create the secret, which is why the
deployer IP is allow-listed. The application uses the Private Endpoint.

If the deployer's public IP changes, update `deployer_ip` and run
`terraform apply`.

## Egress

The private application subnet has `default_outbound_access_enabled = false`.
It has no implicit Internet egress; VNet and Private Endpoint traffic is not
affected. The DMZ VM has its own public IP. If the private workload needs
package updates, add a NAT Gateway to the private subnet and allow 80/443 in the
NSG.

## Verification

```bash
# Storage properties
az storage account show \
  --name "$(terraform output -raw storage_account_name)" \
  --resource-group rg-secure-vnet-prod-01 \
  --query "{sharedKey:allowSharedKeyAccess,publicNetwork:publicNetworkAccess,publicBlob:allowBlobPublicAccess,tls:minimumTlsVersion,https:enableHttpsTrafficOnly}" \
  -o table

# Key Vault properties
az keyvault show \
  --name "$(terraform output -raw key_vault_name)" \
  --query "{rbac:properties.enableRbacAuthorization,purge:properties.enablePurgeProtection,softDelete:properties.softDeleteRetentionInDays}" \
  -o table

# Private Endpoints
az network private-endpoint list \
  --resource-group rg-secure-vnet-prod-01 \
  --query "[].{name:name,status:privateLinkServiceConnections[0].privateLinkServiceConnectionState.status}" \
  -o table

# Application identity permissions
az role assignment list \
  --assignee "$(terraform output -raw app_identity_principal_id)" \
  --all -o table

# Key Vault secret (requires the deployer IP and the Secrets Officer role)
az keyvault secret show \
  --vault-name "$(terraform output -raw key_vault_name)" \
  --name app-db-connection-string \
  --query "{name:name,contentType:contentType,expires:attributes.expires}" \
  -o table
```

From the private VM through Bastion:

```bash
nslookup <storage-name>.blob.core.windows.net
nslookup <key-vault-name>.vault.azure.net
```

The results should be private addresses from the Private Endpoint subnet.
