output "dmz_vm_public_ip" {
  description = "Public IP address of the DMZ web server"
  value       = azurerm_public_ip.dmz.ip_address
}

output "dmz_vm_private_ip" {
  description = "Private IP address of the DMZ web server"
  value       = azurerm_network_interface.dmz.private_ip_address
}

output "private_vm_private_ip" {
  description = "Private IP address of the isolated backend server"
  value       = azurerm_network_interface.private.private_ip_address
}

output "bastion_public_ip" {
  description = "Public IP address of the Azure Bastion host"
  value       = azurerm_public_ip.bastion.ip_address
}

output "storage_account_name" {
  description = "Name of the hardened Storage Account"
  value       = azurerm_storage_account.main.name
}

output "storage_account_id" {
  description = "ARM resource ID of the Storage Account"
  value       = azurerm_storage_account.main.id
}

output "storage_container_id" {
  description = "ARM resource ID of the private blob container"
  value       = azurerm_storage_container.app_data.id
}

output "resource_group_name" {
  description = "Name of the resource group"
  value       = azurerm_resource_group.main.name
}

output "subscription_id" {
  description = "Azure subscription ID"
  value       = data.azurerm_client_config.current.subscription_id
}

output "deployer_object_id" {
  description = "Object ID of the Terraform deployer identity"
  value       = data.azurerm_client_config.current.object_id
}

output "storage_container_name" {
  description = "Private blob container used by the fictional application"
  value       = azurerm_storage_container.app_data.name
}

output "key_vault_name" {
  description = "Name of the Key Vault"
  value       = azurerm_key_vault.main.name
}

output "key_vault_id" {
  description = "ARM resource ID of the Key Vault"
  value       = azurerm_key_vault.main.id
}

output "log_analytics_workspace_id" {
  description = "ARM resource ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.id
}

output "log_analytics_workspace_customer_id" {
  description = "Customer ID (GUID) used by the Log Analytics Query API"
  value       = azurerm_log_analytics_workspace.main.workspace_id
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.name
}

output "policy_assignment_id" {
  description = "Resource ID of the Microsoft cloud security benchmark assignment"
  value       = azurerm_resource_group_policy_assignment.mcsb.id
}

output "key_vault_uri" {
  description = "URI of the Key Vault (not a secret)"
  value       = azurerm_key_vault.main.vault_uri
}

output "app_identity_client_id" {
  description = "Client ID of the application user-assigned managed identity"
  value       = azurerm_user_assigned_identity.app.client_id
}

output "app_identity_principal_id" {
  description = "Principal (object) ID of the application user-assigned managed identity"
  value       = azurerm_user_assigned_identity.app.principal_id
}

output "storage_blob_private_endpoint_ip" {
  description = "Private IP of the Storage Blob Private Endpoint"
  value       = azurerm_private_endpoint.storage_blob.private_service_connection[0].private_ip_address
}

output "key_vault_private_endpoint_ip" {
  description = "Private IP of the Key Vault Private Endpoint"
  value       = azurerm_private_endpoint.key_vault.private_service_connection[0].private_ip_address
}