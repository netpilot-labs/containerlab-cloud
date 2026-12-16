#!/usr/bin/env bash
# The full test behind the dates in the README: up, up again (nothing may change), down. The output goes to
# runs/<date>-<cloud>-<tool>.txt with the project ID and public addresses replaced.
#   test/e2e.sh gcp [pulumi]
set -uo pipefail
cd "$(dirname "$0")/.." || exit
cloud=${1:?usage: test/e2e.sh <cloud> [pulumi]}
if [ "${2:-}" = pulumi ]; then
  # What a second run with nothing to do prints first under "Resources:" (any change is listed above it), and the settings the output must not show or is named after.
  name=pulumi version="pulumi version" unchanged='^ +[0-9]+ unchanged$' settings=pulumi/$cloud/Pulumi.lab.yaml
  project=$(sed -nE 's/^ *clab-[a-z]+:project: *//p' "$settings") machine=$(sed -nE 's/^ *clab-[a-z]+:machine_type: *//p' "$settings")
else
  TF=${TF:-$(command -v terraform || command -v tofu)}; export TF
  name=$(basename "$TF") version="$TF version" unchanged='0 added, 0 changed, 0 destroyed'
  project=${TF_VAR_project:-} machine=${TF_VAR_machine_type:-}
fi
log=$(mktemp); out=runs/$(date -u +%F)-$cloud-$name${machine:+-$machine}.txt; rc=0
step() { printf '\n$ %s   # %s\n' "$*" "$(date -u +%TZ)"; "$@" 2>&1; }
{
  $version | head -1; ansible --version | head -1
  step ./up.sh "$@" || rc=1
  if [ $rc = 0 ]; then step ./up.sh "$@" || rc=1; fi
  step ./down.sh "$@" || rc=1
  printf '\n# %s\n' "$(date -u +%TZ)"
} >"$log"
# The second run must find nothing to do.
if [ "$(grep -c 'changed=0 .*failed=0' "$log")" != 1 ] || ! grep -qE "$unchanged" <<<"$(grep -A1 'Resources:' "$log")"; then
  echo "the second ./up.sh changed something, or a step failed"; rc=1
fi
sed -E $'s/\x1b\\[[0-9;]*m//g' "$log" \
  | sed -E "s/${project:-no-project-set}/my-project/g; s/([^0-9.]|^)(34|35|104|130|136|146)\.[0-9]+\.[0-9]+\.[0-9]+/\1203.0.113.10/g; s/ssh-(ed25519|rsa) [A-Za-z0-9+\/=]+[^\"]*/ssh-ed25519 AAAA.../g; s/\"[0-9.]+\/32\"/\"203.0.113.7\/32\"/g" >"$out"
rm -f "$log"; echo "result=$([ $rc = 0 ] && echo PASS || echo FAIL) $out"; exit $rc
