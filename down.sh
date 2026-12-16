#!/usr/bin/env bash
# One command down: delete everything up.sh created, the disk and the labs on it included.
#   ./down.sh gcp [pulumi]     with the same words you gave up.sh
set -euo pipefail
cd "$(dirname "$0")"
. ./tool.sh

if [ "$tool" = pulumi ]; then
  pulumi -C "$dir" install >/dev/null
  pulumi -C "$dir" destroy --stack lab --yes --skip-preview
else
  "$TF" -chdir="$dir" init -input=false >/dev/null
  "$TF" -chdir="$dir" destroy -input=false -auto-approve
fi
rm -f "$state.ini" "$state.known_hosts"
