# Identity used by the application on the private VM.
resource "azurerm_user_assigned_identity" "app" {
  name                = "id-app-${var.project_name}-${var.environment}-01"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = var.common_tags
}
