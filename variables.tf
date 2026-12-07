variable "location" {
  description = "Azure region where the infrastructure will be deployed"
  type        = string
  default     = "polandcentral"
}

variable "project_name" {
  description = "Project name prefix used in resource naming convention"
  type        = string
  default     = "secure-vnet"

  validation {
    condition = (
      length(var.project_name) >= 3 &&
      length(var.project_name) <= 30 &&
      can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.project_name))
    )
    error_message = "project_name must be 3-30 characters, start with a lowercase letter, and use single hyphens between lowercase alphanumeric groups."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "prod"

  validation {
    condition     = can(regex("^[a-z0-9]{2,12}$", var.environment))
    error_message = "environment must contain 2-12 lowercase letters or digits (for example dev, test or prod)."
  }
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

variable "private_endpoint_subnet_prefix" {
  description = "CIDR prefix for the dedicated Private Endpoint subnet"
  type        = list(string)
  default     = ["10.0.4.0/27"]
}

variable "deployer_ip" {
  description = "Public IPv4 address of the machine running Terraform. Used for Key Vault data-plane access; Storage is private-only. Do not append /32."
  type        = string

  validation {
    condition     = can(cidrhost("${var.deployer_ip}/32", 0))
    error_message = "deployer_ip must be a single public IPv4 address without a CIDR suffix (for example 203.0.113.10)."
  }
}

variable "common_tags" {
  description = "Common tags applied to all Azure resources"
  type        = map(string)
  default = {
    Project   = "Azure-Secure-VNet"
    ManagedBy = "Terraform"
  }
}

variable "ssh_public_key" {
  description = "SSH public key for Linux virtual machines"
  type        = string
  # Dummy key used for offline CI validation (overridden locally via terraform.tfvars)
  default = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQC7vbqajDhA+xL0+P3P8nJ7h2s9kF4mR1wQ8zX5vB2nM6pL9kJ3hG7fD4sA1qW2eR3tY4uI5oP6aS7dF8gH9jK0lZ1xC2vB3nM4qW5eR6tY7uI8oP9aS0dF1gH2jK3lZ4xC5vB6nM7qW8eR9tY0uI1oP2aS3dF4gH5jK6lZ7xC8vB9nM0qW1eR2tY3uI4oP5aS6dF7gH8jK9lZ0xC1vB2nM3qW4eR5tY6uI7oP8aS9dF0gH1jK2lZ3xC4vB5nM6qW7eR8tY9uI0oP1aS2dF3gH4jK5lZ6xC7vB8nM9qW0eR1tY2uI3oP4aS5dF6gH7jK8lZ9xC0vB1nM2qW3eR4tY5uI6oP7aS8dF9gH0jK1lZ2xC3vB4nM5qW6eR7tY8uI9oP0= ci-validation-dummy-key"
}

variable "admin_username" {
  description = "Admin username for Linux virtual machines"
  type        = string
  default     = "azureuser"
}

variable "db_connection_string" {
  description = "Sample application secret stored in Azure Key Vault. This project does not deploy a database; replace it with a real Azure SQL connection string if you add one."
  type        = string
  sensitive   = true
  default     = "Server=tcp:sql-app-prod.database.windows.net,1433;Database=AppProd;Authentication=ActiveDirectoryDefault;Encrypt=True;TrustServerCertificate=False;"
}