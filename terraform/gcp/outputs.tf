output "ip" {
  description = "Public IP address of the VM"
  value       = google_compute_instance.lab.network_interface[0].access_config[0].nat_ip
}

output "user" {
  description = "Login user"
  value       = var.ssh_user
}
