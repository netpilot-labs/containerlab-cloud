#!/usr/bin/env bash
# Which Compute Engine machine families give a VM /dev/kvm. For each machine type: ask for a VM with
# --enable-nested-virtualization, let its startup script print the check to the serial port, read it, delete the VM.
#   ./families.sh [machine-type ...]
# Env: PROJECT, ZONES (tried in order when one has no capacity or lacks the type), CREATE_FLAGS, NAME_PREFIX (of the VM names, default kvmcheck).
set -uo pipefail
PROJECT=${PROJECT:-$(gcloud config get-value project 2>/dev/null)}
ZONES=${ZONES:-us-central1-a us-central1-b us-central1-c us-central1-f us-east1-b us-east4-a}
CREATE_FLAGS=${CREATE_FLAGS:-}
NAME_PREFIX=${NAME_PREFIX:-kvmcheck}
export CLOUDSDK_CORE_PROJECT=$PROJECT CLOUDSDK_CORE_DISABLE_PROMPTS=1
TYPES=("$@"); [ ${#TYPES[@]} -gt 0 ] || TYPES=(n1-standard-2 n2-standard-2 c2-standard-4 c3-standard-4 c4-standard-2 n4-standard-2 n4d-standard-2 e2-standard-2 n2d-standard-2 c3d-standard-4 c4d-standard-2 t2d-standard-2 t2a-standard-2 c4a-standard-2)
CHECK='#!/bin/bash
k=no; [ -e /dev/kvm ] && k=yes
echo "KVMCHECK dev_kvm=$k cpu_flags=$(grep -cE "\b(vmx|svm)\b" /proc/cpuinfo) cpu=$(lscpu | sed -n "s/^Model name: *//p" | head -1)" >/dev/console'
one() {
  local t=$1 vm="$NAME_PREFIX-$1" arch=amd64 out line z
  case $t in t2a*|c4a*|n4a*) arch=arm64;; esac
  for z in $ZONES; do
    out=$(gcloud compute instances create "$vm" --zone="$z" --machine-type="$t" --enable-nested-virtualization \
      --image-family="ubuntu-2404-lts-$arch" --image-project=ubuntu-os-cloud $CREATE_FLAGS \
      --metadata=startup-script="$CHECK" 2>&1) && break
    # Out of capacity or not offered here: the next zone. Anything else is the answer.
    grep -qiE 'ZONE_RESOURCE_POOL_EXHAUSTED|does not have enough resources|does not exist in zone|not available in zone|resource .*machineTypes.* was not found|currently unavailable' <<<"$out" && { z=""; continue; }
    printf '%s | refused in %s | %s\n' "$t" "$z" "$(tr '\n' ' ' <<<"$out" | sed -E "s/projects\/[^/]+/projects\/PROJECT/g; s/ +/ /g" | cut -c1-400)"; return
  done
  [ -n "$z" ] || { printf '%s | no capacity in the zones tried | %s\n' "$t" "$(tail -1 <<<"$out" | cut -c1-200)"; return; }
  for _ in $(seq 40); do
    line=$(gcloud compute instances get-serial-port-output "$vm" --zone="$z" 2>/dev/null | grep -aoE 'KVMCHECK .*' | tail -1); [ -n "$line" ] && break; sleep 6
  done
  printf '%s | created in %s | %s\n' "$t" "$z" "${line:-no answer on the serial port}" | tr -d '\r'
  gcloud compute instances delete "$vm" --zone="$z" --quiet >/dev/null 2>&1 || echo "DELETE FAILED: $vm in $z" >&2
}
echo "# $(date -u +%FT%TZ) --enable-nested-virtualization, Ubuntu 24.04"
for t in "${TYPES[@]}"; do one "$t" & done; wait
echo "# left running: $(gcloud compute instances list --filter="name~^$NAME_PREFIX-" --format='value(name)' | tr '\n' ' ')"
