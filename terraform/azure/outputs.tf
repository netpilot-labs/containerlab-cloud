output "ip" {
  description = "Public IP address of the VM"
  value       = azurerm_public_ip.lab.ip_address
}

output "user" {
  description = "Login user"
  value       = var.ssh_user
}
