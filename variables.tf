variable "location" {
  description = "Azure region where the infrastructure will be deployed"
  type        = string
  default     = "polandcentral"
}

variable "project_name" {
  description = "Project name prefix used in resource naming convention"
  type        = string
  default     = "secure-vnet"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "prod"
}

variable "vnet_address_space" {
  description = "Primary CIDR address space for the Virtual Network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "public_subnet_prefix" {
  description = "CIDR prefix for the Public / DMZ subnet"
  type        = list(string)
  default     = ["10.0.1.0/24"]
}

variable "private_subnet_prefix" {
  description = "CIDR prefix for the Private / Backend subnet"
  type        = list(string)
  default     = ["10.0.2.0/24"]
}

variable "bastion_subnet_prefix" {
  description = "CIDR prefix for the dedicated AzureBastionSubnet"
  type        = list(string)
  default     = ["10.0.3.0/26"]
}

variable "common_tags" {
  description = "Common tags applied to all Azure resources"
  type        = map(string)
  default = {
    Project   = "Azure-Secure-VNet"
    ManagedBy = "Terraform"
  }
}