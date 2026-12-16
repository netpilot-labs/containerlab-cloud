# Deploy containerlab on Google Cloud with Terraform or Pulumi, and Ansible

One command creates a cloud VM that can run [containerlab](https://containerlab.dev) labs, including the kinds that need KVM (VM-based kinds, such as those built with [vrnetlab](https://containerlab.dev/manual/vrnetlab/)). One command deletes it again.

Terraform or Pulumi creates the VM with nested virtualization on. Ansible checks `/dev/kvm`, installs Docker and containerlab, deploys a small lab with one VM-based router and verifies it.

| Cloud | Tool | Up | Down | Last verified | Output |
|---|---|---|---|---|---|
| Google Cloud | Terraform or OpenTofu | `./up.sh gcp` | `./down.sh gcp` | 2026-12-16, containerlab 0.83.0 | [Terraform](runs/2026-12-16-gcp-terraform.txt), [OpenTofu](runs/2026-12-16-gcp-tofu.txt), [Terraform on C4](runs/2026-12-16-gcp-terraform-c4-standard-4.txt) |
| Google Cloud | Pulumi | `./up.sh gcp pulumi` | `./down.sh gcp pulumi` | 2026-12-16, containerlab 0.83.0 | [Pulumi](runs/2026-12-16-gcp-pulumi.txt), [Pulumi on C4](runs/2026-12-16-gcp-pulumi-c4-standard-4.txt) |

## Before you start

- one of these to create the VM:
  - [Terraform](https://developer.hashicorp.com/terraform/install) 1.6 or later, or [OpenTofu](https://opentofu.org/docs/intro/install/)
  - [Pulumi](https://www.pulumi.com/docs/iac/download-install/) with Python 3.10 or later. State is kept in `pulumi/gcp/`, so you need no Pulumi account
- [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/intro_installation.html) (`ansible-core` is enough), on Linux, macOS or WSL
- an SSH key pair, by default `~/.ssh/id_ed25519` (`ssh-keygen -t ed25519` creates it)
- a Google Cloud project with billing and the Compute Engine API enabled, and the [`gcloud` CLI](https://cloud.google.com/sdk/docs/install) signed in: `gcloud auth application-default login`

The VM is billed while it exists, and its disk also while the VM is stopped.

## Up

```bash
git clone https://github.com/netpilot-labs/containerlab-cloud
cd containerlab-cloud
```

Copy the settings file of your tool:

```bash
# Terraform or OpenTofu
cp terraform/gcp/terraform.tfvars.example terraform/gcp/terraform.tfvars
# Pulumi
cp pulumi/gcp/Pulumi.lab.yaml.example pulumi/gcp/Pulumi.lab.yaml
```

Set two values in it: your project ID, and the address you connect from. `curl -4 ifconfig.me` prints the address. Add `/32` to it, as in the example. Then:

```bash
./up.sh gcp          # Terraform or OpenTofu
./up.sh gcp pulumi   # Pulumi
```

It starts without asking for confirmation and took about four minutes in our runs. While the router boots, Ansible prints some `FAILED - RETRYING` lines. That is the wait, not an error.

The last lines print the `ssh` command for the VM. Run it from this folder, then look at the sample lab with `containerlab inspect --all`.

Run the same command again at any time: it changes only what is missing.

| Setting | Default |
|---|---|
| `name`, of the VM and its network | `clab-host` |
| `zone` | `us-central1-a` |
| `machine_type` | `n2-standard-4` |
| `disk_gb` | `50` |
| `ssh_public_key` | `~/.ssh/id_ed25519.pub` |

## What it creates

- **In your project:** a VPC network with one subnet, a firewall rule that allows SSH from your address only, and one Ubuntu 24.04 VM with no service account.
- **On the VM:** Docker and containerlab, from containerlab's [quick setup script](https://containerlab.dev/install/#quick-setup).
- **The sample lab:** [lab/vm-kind.clab.yml](lab/vm-kind.clab.yml), a MikroTik RouterOS CHR router, which runs as a VM inside its container, linked to a Linux container. Both images are public.

Ansible stops with a message if the VM has no `/dev/kvm`. At the end it checks that the router's VM runs on KVM and pings the router from the Linux container.

## Run your own lab

```bash
scp -o UserKnownHostsFile=.state/gcp.known_hosts my-lab.clab.yml clab@<ip>:
ssh -o UserKnownHostsFile=.state/gcp.known_hosts clab@<ip>
containerlab deploy -t my-lab.clab.yml
```

`.state/gcp.known_hosts` holds the VM's host key. With Pulumi the file is `.state/gcp-pulumi.known_hosts`. [The sample lab](lab/vm-kind.clab.yml) shows the format of a lab file.

## Down

```bash
./down.sh gcp          # Terraform or OpenTofu
./down.sh gcp pulumi   # Pulumi
```

This deletes the VM, its disk with everything on it, the firewall rule and the network, without asking for confirmation. It took about two minutes in our runs.

## Which Google Cloud machine types have KVM

Compute Engine accepted the nested virtualization setting on every series below, also on those that then have no `/dev/kvm`. We started one VM of each on 2026-12-16 with [checks/gcp-machine-types.sh](checks/gcp-machine-types.sh) ([output](runs/2026-12-16-gcp-machine-types.txt)):

| `/dev/kvm` present | `/dev/kvm` missing |
|---|---|
| N1, N2, N4, N4D, C2, C3, C4 | E2, N2D, T2D, T2A, C3D, C4A, C4D |

[What containerlab does on a host without KVM](runs/2026-12-16-gcp-e2-no-kvm.txt): a kind that requires it stops at deploy. MikroTik CHR deploys and runs in software emulation.

## How much CPU and memory a VM-based kind needs

[sizing](sizing/README.md) has measured CPU, memory, boot time and disk for eight VM-based kinds, and the script that reads them.

## How it is tested

[`test/e2e.sh`](test/e2e.sh) runs up, up again (which must change nothing), then down, and saves the output in [runs](runs). The Terraform run on `n2-standard-4` signed in with `gcloud auth application-default login`, as described above. The OpenTofu, C4 and Pulumi runs used a short-lived token from `gcloud` instead. In all of them SSH connected directly to the VM's public address.

The [manual commands](runs/2026-12-16-gcp-manual-commands.txt) for the same steps with `gcloud` were run in a new project, also with a direct SSH connection. The same file shows the login through Google's Identity-Aware Proxy with port 22 closed. Project IDs and public addresses in those files are replaced.

By the [NetPilot](https://www.netpilot.io) team. This is not a containerlab project. Questions and fixes: open an issue.

## License

[BSD 3-Clause](LICENSE)
