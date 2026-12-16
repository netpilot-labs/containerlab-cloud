terraform {
  required_version = ">= 1.6"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }
}

provider "google" {
  project = var.project
  zone    = var.zone
}

locals {
  region = join("-", slice(split("-", var.zone), 0, 2))

  # The C4 and N4 families take Hyperdisk only, the older ones take Persistent Disk.
  disk_type = can(regex("^(c4|n4)", var.machine_type)) ? "hyperdisk-balanced" : "pd-balanced"
}

# A network of its own, so nothing depends on (or opens a port in) the project's default network.
resource "google_compute_network" "lab" {
  name                    = var.name
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "lab" {
  name          = var.name
  region        = local.region
  network       = google_compute_network.lab.id
  ip_cidr_range = "10.10.0.0/24"
}

resource "google_compute_firewall" "ssh" {
  name          = "${var.name}-ssh"
  network       = google_compute_network.lab.id
  source_ranges = var.ssh_source_ranges
  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

resource "google_compute_instance" "lab" {
  name         = var.name
  machine_type = var.machine_type

  # Gives the VM the CPU's virtualization feature, and with it /dev/kvm. Compute Engine accepts this on
  # machine types that cannot deliver it, so the playbook checks the device before it goes on.
  advanced_machine_features {
    enable_nested_virtualization = true
  }

  boot_disk {
    initialize_params {
      image = var.image
      size  = var.disk_gb
      type  = local.disk_type
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.lab.id
    access_config {}
  }

  metadata = {
    ssh-keys       = "${var.ssh_user}:${trimspace(file(pathexpand(var.ssh_public_key)))}"
    enable-oslogin = "FALSE"
  }
}
