#!/usr/bin/env bash
# One command up: create the VM with Terraform or Pulumi, then prepare it and deploy the sample lab with Ansible.
#   ./up.sh gcp            Terraform or OpenTofu, whichever is installed
#   ./up.sh gcp pulumi     Pulumi
# Settings: terraform/<cloud>/terraform.tfvars (or TF_VAR_<name> in the environment), pulumi/<cloud>/Pulumi.lab.yaml.
set -euo pipefail
cd "$(dirname "$0")"
. ./tool.sh
command -v ansible-playbook >/dev/null || { echo "install Ansible first" >&2; exit 2; }

if [ "$tool" = pulumi ]; then
  [ -f "$dir/Pulumi.lab.yaml" ] || { echo "copy $dir/Pulumi.lab.yaml.example to $dir/Pulumi.lab.yaml and set your values" >&2; exit 2; }
  pulumi -C "$dir" install >/dev/null
  pulumi -C "$dir" stack select --create lab
  pulumi -C "$dir" up --stack lab --refresh --yes --skip-preview
  ip=$(pulumi -C "$dir" stack output --stack lab ip) user=$(pulumi -C "$dir" stack output --stack lab user)
else
  "$TF" -chdir="$dir" init -input=false >/dev/null
  "$TF" -chdir="$dir" apply -input=false -auto-approve
  ip=$("$TF" -chdir="$dir" output -raw ip) user=$("$TF" -chdir="$dir" output -raw user)
fi

# Host keys go to a file of this deployment, so a reused address never clashes with your own known_hosts.
mkdir -p .state
printf '%s ansible_host=%s ansible_user=%s\n' "$cloud" "$ip" "$user" >"$state.ini"
export ANSIBLE_SSH_ARGS="-o ControlMaster=auto -o ControlPersist=60s -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$PWD/$state.known_hosts"
ansible-playbook -i "$state.ini" ansible/site.yml

echo
echo "Ready:     ssh -o UserKnownHostsFile=$state.known_hosts $user@$ip"
echo "Take down: ./down.sh $*"
