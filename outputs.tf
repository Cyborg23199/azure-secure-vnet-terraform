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