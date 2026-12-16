"""One VM on Google Cloud with /dev/kvm: the same resources, settings and outputs as terraform/gcp."""

from pathlib import Path

import pulumi
import pulumi_gcp as gcp

# Settings: Pulumi.lab.yaml in this folder.
config = pulumi.Config()
project = config.require("project")
ssh_source_ranges = config.require_object("ssh_source_ranges")
zone = config.get("zone", "us-central1-a")
name = config.get("name", "clab-host")
# It must be a series with nested virtualization, see the README.
machine_type = config.get("machine_type", "n2-standard-4")
disk_gb = config.get_int("disk_gb", 50)
image = config.get("image", "ubuntu-os-cloud/ubuntu-2404-lts-amd64")
ssh_user = config.get("ssh_user", "clab")
ssh_public_key = Path(config.get("ssh_public_key", "~/.ssh/id_ed25519.pub")).expanduser().read_text().strip()

region = zone.rsplit("-", 1)[0]

# The C4 and N4 families take Hyperdisk only, the older ones take Persistent Disk.
disk_type = "hyperdisk-balanced" if machine_type.startswith(("c4", "n4")) else "pd-balanced"

google = pulumi.ResourceOptions(provider=gcp.Provider("google", project=project, zone=zone))

# A network of its own, so nothing depends on (or opens a port in) the project's default network.
network = gcp.compute.Network("lab", name=name, auto_create_subnetworks=False, opts=google)

subnetwork = gcp.compute.Subnetwork(
    "lab",
    name=name,
    region=region,
    network=network.id,
    ip_cidr_range="10.10.0.0/24",
    opts=google,
)

gcp.compute.Firewall(
    "ssh",
    name=f"{name}-ssh",
    network=network.id,
    source_ranges=ssh_source_ranges,
    allows=[{"protocol": "tcp", "ports": ["22"]}],
    opts=google,
)

vm = gcp.compute.Instance(
    "lab",
    name=name,
    machine_type=machine_type,
    # Gives the VM the CPU's virtualization feature, and with it /dev/kvm. Compute Engine accepts this on
    # machine types that cannot deliver it, so the playbook checks the device before it goes on.
    advanced_machine_features={"enable_nested_virtualization": True},
    boot_disk={"initialize_params": {"image": image, "size": disk_gb, "type": disk_type}},
    network_interfaces=[{"subnetwork": subnetwork.id, "access_configs": [{}]}],
    metadata={"ssh-keys": f"{ssh_user}:{ssh_public_key}", "enable-oslogin": "FALSE"},
    opts=google,
)

pulumi.export("ip", vm.network_interfaces[0].access_configs[0].nat_ip)
pulumi.export("user", ssh_user)
