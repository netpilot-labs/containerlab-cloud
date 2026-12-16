variable "project" {
  description = "Google Cloud project ID"
  type        = string
}

variable "zone" {
  description = "Zone for the VM"
  type        = string
  default     = "us-central1-a"
}

variable "name" {
  description = "Name of the VM and its network"
  type        = string
  default     = "clab-host"
}

variable "machine_type" {
  description = "Machine type. It must be a series with nested virtualization, see the README"
  type        = string
  default     = "n2-standard-4"
}

variable "disk_gb" {
  description = "Boot disk size in GB"
  type        = number
  default     = 50
}

variable "image" {
  description = "Boot image"
  type        = string
  default     = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
}

variable "ssh_user" {
  description = "Login user created on the VM"
  type        = string
  default     = "clab"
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
