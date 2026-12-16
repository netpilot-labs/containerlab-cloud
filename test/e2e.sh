#!/usr/bin/env bash
# The full test behind the dates in the README: up, up again (nothing may change), down. The output goes to
# runs/<date>-<cloud>-<tool>.txt with the project ID and public addresses replaced.
#   test/e2e.sh gcp
set -uo pipefail
cd "$(dirname "$0")/.." || exit
cloud=${1:?usage: test/e2e.sh <cloud>}; TF=${TF:-$(command -v terraform || command -v tofu)}
log=$(mktemp); out=runs/$(date -u +%F)-$cloud-$(basename "$TF")${TF_VAR_machine_type:+-$TF_VAR_machine_type}.txt; rc=0
step() { printf '\n$ %s   # %s\n' "$*" "$(date -u +%TZ)"; "$@" 2>&1; }
{
  "$TF" version | head -1; ansible --version | head -1
  step ./up.sh "$cloud" || rc=1
  if [ $rc = 0 ]; then step ./up.sh "$cloud" || rc=1; fi
  step ./down.sh "$cloud" || rc=1
  printf '\n# %s\n' "$(date -u +%TZ)"
} >"$log"
# The second run must find nothing to do.
if [ "$(grep -c 'changed=0 .*failed=0' "$log")" != 1 ] || ! grep -q '0 added, 0 changed, 0 destroyed' "$log"; then
  echo "the second ./up.sh changed something, or a step failed"; rc=1
fi
sed -E $'s/\x1b\\[[0-9;]*m//g' "$log" \
  | sed -E "s/${TF_VAR_project:-no-project-set}/my-project/g; s/([^0-9.]|^)(34|35|104|130|136|146)\.[0-9]+\.[0-9]+\.[0-9]+/\1203.0.113.10/g; s/ssh-(ed25519|rsa) [A-Za-z0-9+\/=]+[^\"]*/ssh-ed25519 AAAA.../g; s/\"[0-9.]+\/32\"/\"203.0.113.7\/32\"/g" >"$out"
rm -f "$log"; echo "result=$([ $rc = 0 ] && echo PASS || echo FAIL) $out"; exit $rc
