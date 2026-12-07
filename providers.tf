terraform {
  required_version = ">= 1.9.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.12"
    }
  }
}

provider "azurerm" {
  features {
    storage {
      # Terraform manages Storage through ARM; application data access uses
      # Entra ID and the private endpoint.
      data_plane_available = false
    }
  }
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

locals {
  # Keep generated PaaS names within the 24-character Azure limit.
  project_slug = replace(lower(var.project_name), "-", "")
  name_suffix  = random_string.suffix.result

  storage_account_base = "st${local.project_slug}${var.environment}"
  storage_account_name = lower("${substr(local.storage_account_base, 0, 18)}${local.name_suffix}")

  key_vault_name_full = "kv-${replace(lower(var.project_name), "secure-", "sec")}-${var.environment}-${local.name_suffix}"
  key_vault_name      = length(local.key_vault_name_full) <= 24 ? local.key_vault_name_full : lower("kv-${substr(local.project_slug, 0, 6)}-${substr(var.environment, 0, 4)}-${local.name_suffix}")
}
