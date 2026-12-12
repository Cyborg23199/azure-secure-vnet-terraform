# Azure Secure Virtual Network with Terraform

Infrastructure as Code for a segmented Azure network with a private
application tier, Azure Bastion, Key Vault and a private-only Storage Account.

The project follows patterns used in production:
network segmentation, NSGs, Private Endpoints, managed identity, least-privilege
RBAC, and data-protection features on PaaS services.

## Architecture

```mermaid
flowchart LR
  Internet((Internet))
  Admin((Admin))

  subgraph VNet["VNet 10.0.0.0/16"]
    subgraph DMZ["DMZ 10.0.1.0/24"]
      WEB["DMZ VM<br/>Nginx TLS + Public IP"]
    end
    subgraph APP["Private app 10.0.2.0/24"]
      VM["Private App VM<br/>User-assigned identity"]
    end
    subgraph BASTION["AzureBastionSubnet 10.0.3.0/26"]
      BAS["Azure Bastion"]
    end
    subgraph PE["Private endpoints 10.0.4.0/27"]
      PES["PE Storage Blob"]
      PEK["PE Key Vault"]
    end
  end

  ST[(Storage Account<br/>Entra ID only)]
  KV[(Key Vault<br/>RBAC + purge protection)]
  NSG["NSGs<br/>public + private"]
  SUB["Subscription<br/>Activity Log"]

  subgraph OBS["Monitoring and governance"]
    LOG[(Log Analytics Workspace)]
    POL["Azure Policy<br/>MCSB audit"]
    REP["Compliance report"]
  end

  Internet -->|"80 / 443"| WEB
  Admin -->|"443"| BAS
  BAS -->|"22"| WEB
  BAS -->|"22"| VM
  WEB -->|"8080"| VM
  VM -.-> PES -.-> ST
  VM -.-> PEK -.-> KV
  KV -.->|"AuditEvent"| LOG
  NSG -.->|"Event / RuleCounter"| LOG
  SUB -.->|"Activity Log"| LOG
  TF["Terraform / az login"] -->|"ARM control plane"| ST
  TF -->|"ARM + Key Vault data plane<br/>deployer IP allow-list"| KV
  TF -->|"assigns"| POL
  POL -.->|"findings"| REP
```

### Network Layout

| Subnet | CIDR | Purpose |
|---|---|---|
| `snet-public-dmz-01` | `10.0.1.0/24` | Public Nginx HTTPS endpoint |
| `snet-private-app-01` | `10.0.2.0/24` | Private application VM; no public IP, no implicit Internet egress |
| `AzureBastionSubnet` | `10.0.3.0/26` | Azure Bastion |
| `snet-private-endpoints-01` | `10.0.4.0/27` | Private Endpoints for Storage and Key Vault |

## What the Project Builds

### Network and access

- Resource group, VNet and four subnets in `network.tf`.
- NSGs in `security.tf`:
  - DMZ accepts HTTP/HTTPS from the Internet and SSH only from the Bastion
    subnet.
  - Private application subnet accepts SSH from Bastion and port 8080 from the
    DMZ, then denies other VNet inbound traffic.
- Azure Bastion in `bastion.tf`; SSH is not exposed to the Internet.
- The private application subnet has no implicit Internet egress. PaaS access
  goes through Private Endpoints.

### Compute and identity

- Two Ubuntu VMs in `compute.tf`: a public DMZ web server and a private
  application server.
- `identity.tf` creates a user-assigned managed identity.
- The private VM uses that identity for Key Vault and Storage access. No secret
  is stored on the VM.

### Storage

`storage.tf` creates a `StorageV2` account with:

- TLS 1.2 and HTTPS-only traffic,
- Shared Key authentication disabled,
- anonymous blob access disabled,
- public network access disabled,
- blob versioning, blob soft delete and container soft delete,
- a private blob container,
- a Private Endpoint,
- a container-scoped `Storage Blob Data Contributor` role for the application
  identity.

Terraform manages the Storage Account and container through the ARM control
plane. The application uses the Storage data plane through Entra ID and the
Private Endpoint. This keeps the code simple and avoids giving Terraform
long-lived data-plane permissions.

### Key Vault

`keyvault.tf` creates a Key Vault with:

- Azure RBAC authorization,
- soft delete and purge protection,
- a firewall that denies public access except the Terraform deployer IP,
- a sample secret,
- a Private Endpoint,
- `Key Vault Secrets Officer` for the deployer and `Key Vault Secrets User`
  for the application identity.

### Private connectivity

`private_endpoints.tf` creates:

- Private DNS zones and VNet links,
- a Private Endpoint for Blob Storage,
- a Private Endpoint for Key Vault.

The application resolves the normal service FQDNs to private IP addresses in
the `10.0.4.0/27` subnet.

## Security Model

| Layer | Control |
|---|---|
| Network | VNet segmentation, NSGs, no public IP on the application VM, private subnets |
| Private access | Private Endpoints and Private DNS for Storage and Key Vault |
| Authentication | Microsoft Entra ID for the deployer and the application managed identity |
| Authorization | Azure RBAC with separate deployer and application roles |
| Secrets | Key Vault RBAC, soft delete, purge protection |
| Data | TLS 1.2, HTTPS-only, no Shared Key, no anonymous blobs, versioning, soft delete |

### RBAC Matrix

| Principal | Role | Scope | Purpose |
|---|---|---|---|
| Terraform deployer | `Key Vault Secrets Officer` | Key Vault | Create and update the sample secret |
| Application identity | `Storage Blob Data Contributor` | Blob container | Read and write blobs |
| Application identity | `Key Vault Secrets User` | Key Vault | Read secret values |
| Human operator | `Owner` / `Contributor` | Subscription | Provisioning only; not used by the application |

The `Owner`/`Contributor` role is a control-plane role. It does not grant access
to blob data or secret values; those require the data-plane roles above.

Detailed IAM description and access tests: [`docs/iam.md`](docs/iam.md).

## Repository Structure

```text
.
├── .github/workflows/terraform-ci.yml  # fmt, validate, TFLint, Trivy
├── .gitignore
├── .tflint.hcl                         # TFLint azurerm ruleset
├── providers.tf                        # Provider versions, naming locals
├── variables.tf                        # Inputs and validation
├── network.tf                          # Resource Group, VNet, subnets
├── security.tf                         # NSGs and subnet associations
├── bastion.tf                          # Azure Bastion and public IP
├── compute.tf                          # NICs and Ubuntu VMs
├── identity.tf                         # Application managed identity
├── storage.tf                          # Storage Account, container and RBAC
├── keyvault.tf                         # Key Vault, secret and RBAC
├── private_endpoints.tf                # Private Endpoints and Private DNS
├── monitoring.tf                       # Log Analytics and diagnostic settings
├── governance.tf                       # Audit policy assignment
├── outputs.tf
├── terraform.tfvars.example
├── docs/security-design.md             # Security model and verification
├── docs/iam.md                         # IAM model and access tests
├── docs/monitoring.md                  # Logs, policy and verification
├── scripts/iam/verify-role-assignments.sh
├── scripts/iam/private-vm-access-test.py
├── scripts/audit/export-policy-compliance.sh
└── README.md
```

## Prerequisites

- Terraform `>= 1.9.0`
- Azure CLI authenticated with `az login`
- An Azure subscription
- An SSH key pair

## Deployment

1. Authenticate to Azure:

   ```bash
   az login --use-device-code
   ```

2. Create the local variables file:

   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

   Set `ssh_public_key` and `deployer_ip`. Find the public IP with:

   ```bash
   curl -s https://api.ipify.org
   ```

   `deployer_ip` is used for Key Vault data-plane access from the machine that
   runs Terraform. Storage is private-only and does not use this value.

3. Initialize and validate:

   ```bash
   terraform init
   terraform fmt -recursive
   terraform validate
   ```

4. Review and apply:

   ```bash
   terraform plan
   terraform apply
   ```

5. Read the outputs:

   ```bash
   terraform output
   ```

## Verification

```bash
# Storage properties (ARM)
az storage account show \
  --name "$(terraform output -raw storage_account_name)" \
  --resource-group rg-secure-vnet-prod-01 \
  --query "{sharedKey:allowSharedKeyAccess,publicNetwork:publicNetworkAccess,publicBlob:allowBlobPublicAccess,tls:minimumTlsVersion,https:enableHttpsTrafficOnly}" \
  -o table

# Key Vault RBAC and purge protection
az keyvault show \
  --name "$(terraform output -raw key_vault_name)" \
  --query "{rbac:properties.enableRbacAuthorization,purge:properties.enablePurgeProtection,softDelete:properties.softDeleteRetentionInDays}" \
  -o table

# Private Endpoints
az network private-endpoint list \
  --resource-group rg-secure-vnet-prod-01 \
  --query "[].{name:name,status:privateLinkServiceConnections[0].privateLinkServiceConnectionState.status}" \
  -o table

# Role assignments for the application identity
az role assignment list \
  --assignee "$(terraform output -raw app_identity_principal_id)" \
  --all -o table
```

From the private VM (connect through Bastion), check DNS:

```bash
nslookup <storage-name>.blob.core.windows.net
nslookup <key-vault-name>.vault.azure.net
```

Both names should resolve to addresses in `10.0.4.0/27`, not public IPs.
Detailed checks are in [`docs/security-design.md`](docs/security-design.md).

## Monitoring

Audit logs are sent to Log Analytics:

- Key Vault `AuditEvent` for secret operations,
- NSG event and rule-counter logs,
- subscription Activity Log for control-plane changes.

Queries, verification and cost notes: [`docs/monitoring.md`](docs/monitoring.md).

The resource group also has an audit-only Microsoft cloud security benchmark
assignment. The compliance report is generated with:

```bash
./scripts/audit/export-policy-compliance.sh
```

## Operational Notes

- **Storage is private-only.** Neither the deployer workstation nor the
  Internet can reach its data plane. Use the private VM or another resource in
  the VNet to test application access.
- **Terraform manages the container, not blobs.** The container is created
  through ARM (`storage_account_id`). Blob operations (`azurerm_storage_blob`)
  use the data plane; to manage blobs with Terraform, run Terraform from inside
  the VNet with a data-plane role, or add a controlled public path and role.
- **Key Vault allows the deployer IP.** Terraform needs the Key Vault data
  plane to manage the secret. If your public IP changes, update
  `deployer_ip` and run `terraform apply`.
- **No implicit Internet egress on the private subnet.** For package updates,
  add a NAT Gateway and allow outbound 80/443 in the NSG.
- **Port 8080 is internal.** Ports 80/443 are published on the DMZ VM. Port
  8080 is allowed only from the DMZ subnet to the private application VM; it
  is not exposed to the Internet. The sample Nginx configuration serves a
  static page; a `proxy_pass` block can be added when the application is
  implemented.
- **Cleanup:** `terraform destroy` removes the environment. Key Vault purge
  protection keeps the vault soft-deleted for the retention period.
