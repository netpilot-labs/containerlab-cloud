output "ip" {
  description = "Public IP address of the VM"
  value       = aws_instance.lab.public_ip
}

output "user" {
  description = "Login user of the Ubuntu image"
  value       = "ubuntu"
}
