resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}-01"
  location = var.location
  tags     = var.common_tags
}

resource "azurerm_virtual_network" "main" {
  name                = "vnet-${var.project_name}-${var.environment}-01"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  address_space       = var.vnet_address_space
  tags                = var.common_tags
}

resource "azurerm_subnet" "public" {
  name                 = "snet-public-dmz-01"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = var.public_subnet_prefix
}

resource "azurerm_subnet" "private" {
  name                 = "snet-private-app-01"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = var.private_subnet_prefix

  # No implicit Internet egress; If we need to for example update workload, we need to add a NAT Gateway
  default_outbound_access_enabled = false
}

# Azure Bastion requires this exact subnet name and a minimum /26 prefix
resource "azurerm_subnet" "bastion" {
  name                 = "AzureBastionSubnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = var.bastion_subnet_prefix
}

# Dedicated subnet for Private Endpoints.
resource "azurerm_subnet" "private_endpoints" {
  name                 = "snet-private-endpoints-01"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = var.private_endpoint_subnet_prefix

  default_outbound_access_enabled = false
}
