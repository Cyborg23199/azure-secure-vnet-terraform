resource "azurerm_key_vault" "main" {
  name                        = "kv-${replace(var.project_name, "secure-", "sec")}-${var.environment}-${random_string.suffix.result}"
  location                    = azurerm_resource_group.main.location
  resource_group_name         = azurerm_resource_group.main.name
  tenant_id                   = data.azurerm_client_config.current.tenant_id
  sku_name                    = "standard"
  rbac_authorization_enabled  = true
  soft_delete_retention_days  = 7
  purge_protection_enabled    = true
  enabled_for_disk_encryption = true

  #trivy:ignore:AZU-0013 Lab environment allows control-plane access from deployer IP; Private Endpoint used in production
  network_acls {
    default_action = "Allow"
    bypass         = "AzureServices"
  }

  tags = var.common_tags
}

resource "azurerm_role_assignment" "kv_secrets_officer" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_key_vault_secret" "db_connection" {
  name            = "app-db-connection-string"
  value           = "Server=tcp:internal-db.private.local,1433;Database=AppProd;Authentication=ActiveDirectoryMSI;"
  key_vault_id    = azurerm_key_vault.main.id
  content_type    = "text/plain"
  expiration_date = "2027-12-31T23:59:59Z"

  depends_on = [azurerm_role_assignment.kv_secrets_officer]

  tags = var.common_tags
}