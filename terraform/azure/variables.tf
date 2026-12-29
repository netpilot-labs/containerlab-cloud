variable "subscription_id" {
  description = "Azure subscription ID"
  type        = string
}

variable "location" {
  description = "Azure region for the VM"
  type        = string
  default     = "eastus"
}

variable "ssh_user" {
  description = "Login user created on the VM"
  type        = string
  default     = "clab"
}

variable "name" {
  description = "Name of the VM and its network"
  type        = string
  default     = "clab-host"
}

variable "machine_type" {
  description = "VM size. It must be a series with nested virtualization"
  type        = string
  default     = "Standard_D4s_v5"
}

variable "disk_gb" {
  description = "Boot disk size in GB"
  type        = number
  default     = 50
}

variable "ssh_public_key" {
  description = "Path to your SSH public key"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "ssh_source_ranges" {
  description = "CIDR ranges allowed to reach the VM over SSH, for example [\"203.0.113.7/32\"]"
  type        = list(string)
}
