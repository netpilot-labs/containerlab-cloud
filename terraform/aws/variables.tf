variable "region" {
  description = "AWS region for the VM"
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Name of the VM and its network"
  type        = string
  default     = "clab-host"
}

variable "machine_type" {
  description = "Instance type. It must be one that supports nested virtualization"
  type        = string
  default     = "m8i.xlarge"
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
