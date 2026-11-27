# Secure Virtual Network Architecture in Microsoft Azure (Terraform)

Infrastructure as Code (IaC) implementation of a segmented, zero-trust network architecture on Microsoft Azure using HashiCorp Terraform.

## Architecture Overview

This project deploys a multi-tier network topology designed to isolate backend workloads from direct Internet exposure:

- **Virtual Network (`10.0.0.0/16`)**:
  - **Public / DMZ Subnet (`10.0.1.0/24`)**: Hosts public-facing web workloads (Ubuntu Linux + Nginx) protected by a dedicated Network Security Group.
  - **Private Subnet (`10.0.2.0/24`)**: Hosts isolated internal workloads with **no Public IP address**, denying all direct inbound Internet traffic.
  - **AzureBastionSubnet (`10.0.3.0/26`)**: Dedicated managed subnet for secure, browser-based SSH access via Azure Bastion over TLS (port 443).
- **Network Security Groups (NSGs)**: Stateful Layer 3/4 traffic filtering enforcing least-privilege access between network tiers.

## Repository Structure

```text
.
├── .gitignore          # Excludes local state files, provider binaries, and secrets
├── .terraform.lock.hcl # Provider dependency lock file for reproducible builds
├── providers.tf        # Terraform and azurerm provider version constraints
├── variables.tf        # Parameterized network CIDRs, region, and resource tags
├── network.tf          # Resource Group, Virtual Network, and Subnets
├── security.tf         # Network Security Groups, rules, and subnet associations
├── bastion.tf          # Azure Bastion Host and Standard Public IP
├── compute.tf          # Network Interfaces (NICs) and Ubuntu Virtual Machines
├── outputs.tf          # Key deployment outputs (IP addresses, Bastion details)
└── README.md           # Project documentation
```

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/downloads) `>= 1.5.0`
- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) authenticated via `az login`
- Active Microsoft Azure subscription

## Deployment Lifecycle

1. **Authenticate to Azure**:
   ```bash
   az login --use-device-code
   ```

2. **Initialize Terraform**:
   ```bash
   terraform init
   ```

3. **Format and Validate Configuration**:
   ```bash
   terraform fmt -check
   terraform validate
   ```

4. **Preview and Apply Infrastructure**:
   ```bash
   terraform plan
   terraform apply
   ```

5. **Clean Up Resources (Cost Optimization)**:
   ```bash
   terraform destroy
   ```