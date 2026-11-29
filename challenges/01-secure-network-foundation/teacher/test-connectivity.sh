#!/usr/bin/env bash
# Tests the Lab 1 network rules from the lab's own VMs. It creates and changes no Azure resources;
# it only runs probe commands inside the VMs through Azure Run Command.
#
# Usage: bash test-connectivity.sh <suffix> [environment]     environment defaults to dev
#
# TCP tests use port 22 because the SSH server already listens on every VM.
set -euo pipefail

SUFFIX="${1:-}"
ENVIRONMENT="${2:-dev}"
[[ -n "$SUFFIX" ]] || { echo "Usage: bash test-connectivity.sh <suffix> [environment]" >&2; exit 1; }

NAME_SUFFIX="snf-${ENVIRONMENT}-${SUFFIX}"
RG="rg-${NAME_SUFFIX}"
FAILURES=0

# The Windows build of az, called from WSL, ends its lines with \r.
private_ip() {
  az vm show --show-details --resource-group "$RG" --name "vm-$1-${NAME_SUFFIX}" \
    --query privateIps --output tsv | tr -d '\r'
}

echo "Reading the VM addresses in $RG"
APP_IP="$(private_ip app)"
DATA_IP="$(private_ip data)"
MGMT_IP="$(private_ip mgmt)"

# check <tcp|ping> <source role> <target role> <target ip> <open|blocked>
check() {
  local type="$1" source="$2" target="$3" ip="$4" expected="$5" probe message actual

  if [[ "$type" == "tcp" ]]; then
    probe="nc -z -w 5 $ip 22"
  else
    probe="ping -c 3 -W 2 $ip >/dev/null"
  fi

  message="$(az vm run-command invoke --resource-group "$RG" --name "vm-${source}-${NAME_SUFFIX}" \
    --command-id RunShellScript \
    --scripts "if $probe; then echo RESULT=open; else echo RESULT=blocked; fi" \
    --query "value[0].message" --output tsv | tr -d '\r' || true)"

  # A missing result is a failure: it must never count as "blocked".
  actual="$(grep -oE 'RESULT=(open|blocked)' <<<"$message" | cut -d= -f2 || true)"

  if [[ "$actual" == "$expected" ]]; then
    echo "PASS  $type  $source -> $target  $actual"
  else
    echo "FAIL  $type  $source -> $target  expected $expected, got ${actual:-no result}"
    FAILURES=$((FAILURES + 1))
  fi
}

# The data subnet accepts traffic from the app subnet only.
# The open results also show that the app VM can connect and that the data VM listens.
check tcp app data "$DATA_IP" open
check ping app data "$DATA_IP" open
check tcp mgmt data "$DATA_IP" blocked
check ping mgmt data "$DATA_IP" blocked

# The app subnet accepts SSH from the mgmt subnet only.
check tcp mgmt app "$APP_IP" open
check tcp data app "$APP_IP" blocked

# The mgmt subnet accepts nothing from the virtual network.
check tcp app mgmt "$MGMT_IP" blocked

echo
echo "Failures: $FAILURES"
[[ "$FAILURES" -eq 0 ]]
