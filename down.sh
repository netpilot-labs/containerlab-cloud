#!/usr/bin/env bash
# One command down: delete everything up.sh created, the disk and the labs on it included.
#   ./down.sh gcp
set -euo pipefail
cd "$(dirname "$0")"
cloud=${1:-}; dir=terraform/$cloud
[ -n "$cloud" ] && [ -d "$dir" ] || { echo "usage: ./down.sh <$(ls terraform | paste -sd'|' -)>" >&2; exit 2; }
TF=${TF:-$(command -v terraform || command -v tofu || true)}
[ -n "$TF" ] || { echo "install Terraform or OpenTofu first" >&2; exit 2; }
"$TF" -chdir="$dir" init -input=false >/dev/null
"$TF" -chdir="$dir" destroy -input=false -auto-approve
rm -f ".state/$cloud.ini" ".state/$cloud.known_hosts"
