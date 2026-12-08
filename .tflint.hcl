plugin "azurerm" {
  enabled = true
  version = "0.33.0"
  source  = "github.com/terraform-linters/tflint-ruleset-azurerm"
}

# The environment is intentionally destroyable; prevent_destroy would block
# `terraform destroy`.
rule "azurerm_resources_missing_prevent_destroy" {
  enabled = false
}

