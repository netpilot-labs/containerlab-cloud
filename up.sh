#!/usr/bin/env bash
# One command up: create the VM with Terraform, then prepare it and deploy the sample lab with Ansible.
#   ./up.sh gcp
# Settings: terraform/<cloud>/terraform.tfvars, or TF_VAR_<name> in the environment.
set -euo pipefail
cd "$(dirname "$0")"
cloud=${1:-}; dir=terraform/$cloud
[ -n "$cloud" ] && [ -d "$dir" ] || { echo "usage: ./up.sh <$(ls terraform | paste -sd'|' -)>" >&2; exit 2; }
TF=${TF:-$(command -v terraform || command -v tofu || true)}
[ -n "$TF" ] || { echo "install Terraform or OpenTofu first" >&2; exit 2; }
command -v ansible-playbook >/dev/null || { echo "install Ansible first" >&2; exit 2; }

"$TF" -chdir="$dir" init -input=false >/dev/null
"$TF" -chdir="$dir" apply -input=false -auto-approve
ip=$("$TF" -chdir="$dir" output -raw ip) user=$("$TF" -chdir="$dir" output -raw user)

# Host keys go to a file of this deployment, so a reused address never clashes with your own known_hosts.
mkdir -p .state
printf '%s ansible_host=%s ansible_user=%s\n' "$cloud" "$ip" "$user" >".state/$cloud.ini"
export ANSIBLE_SSH_ARGS="-o ControlMaster=auto -o ControlPersist=60s -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$PWD/.state/$cloud.known_hosts"
ansible-playbook -i ".state/$cloud.ini" ansible/site.yml

echo
echo "Ready:     ssh -o UserKnownHostsFile=.state/$cloud.known_hosts $user@$ip"
echo "Take down: ./down.sh $cloud"
