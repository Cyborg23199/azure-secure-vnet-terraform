data "azurerm_policy_set_definition" "mcsb" {
  display_name = "Microsoft cloud security benchmark"
}

resource "azurerm_resource_group_policy_assignment" "mcsb" {
  name                 = "mcsb-audit"
  resource_group_id    = azurerm_resource_group.main.id
  policy_definition_id = data.azurerm_policy_set_definition.mcsb.id
  display_name         = "Microsoft cloud security benchmark (audit)"
  description          = "Audit the lab resources against the Microsoft cloud security benchmark."
  enforce              = false
  location             = azurerm_resource_group.main.location

  # MCSB contains DeployIfNotExists definitions, so the assignment needs an identity.
  identity {
    type = "SystemAssigned"
  }

  metadata = jsonencode({
    category = "Security"
    version  = "1.0"
  })
}
