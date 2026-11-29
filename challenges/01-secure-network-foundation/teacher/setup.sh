#!/usr/bin/env bash
# Teacher setup for the "Secure network foundation" capstone.
#
# Creates, idempotently, the shared storage used for the learners' Terraform state, and registers
# the resource providers the lab needs. Learners create everything else themselves with Terraform.
#
# Usage: ./setup.sh [-p prefix] [-l location] [-s subscription_id] [-n]
#   -p  short lowercase prefix used in names (2-8 letters or digits)  default: snf
#   -l  Azure region for the state storage                          default: francecentral
#   -s  subscription id (default: the current az subscription)
#   -n  dry run: print the az commands that would create something, change nothing
set -euo pipefail

PREFIX="snf"
LOCATION="francecentral"
SUBSCRIPTION=""
DRY_RUN=0

usage() { sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

while getopts "p:l:s:nh" opt; do
  case "$opt" in
    p) PREFIX="$OPTARG" ;;
    l) LOCATION="$OPTARG" ;;
    s) SUBSCRIPTION="$OPTARG" ;;
    n) DRY_RUN=1 ;;
    h) usage 0 ;;
    *) usage 1 ;;
  esac
done

[[ "$PREFIX" =~ ^[a-z0-9]{2,8}$ ]] || { echo "Prefix must be 2-8 lowercase letters or digits." >&2; exit 1; }

# The Windows build of az, called from WSL, ends its lines with \r: strip it from every value we capture.
azq() { az "$@" | tr -d '\r'; }

azq account show --query id -o tsv >/dev/null 2>&1 || { echo "Not logged in: run 'az login' first." >&2; exit 1; }
[[ -n "$SUBSCRIPTION" ]] || SUBSCRIPTION="$(azq account show --query id -o tsv)"
SUBSCRIPTION="$(printf '%s' "$SUBSCRIPTION" | tr 'A-Z' 'a-z')"

# Deterministic names: running the script again targets the same resources.
HASH="$(printf '%s' "$SUBSCRIPTION" | sha1sum | cut -c1-6)"
RG="rg-${PREFIX}-tfstate"
SA="st${PREFIX}tf${HASH}"
CONTAINER="tfstate"

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then echo "[dry-run] $*"; else "$@"; fi
}

echo "Subscription : $SUBSCRIPTION"
echo "Region       : $LOCATION"
echo "State group  : $RG"
echo "State storage: $SA"
[[ "$DRY_RUN" -eq 1 ]] && echo "(dry run: nothing will be created)"
echo

echo "== Resource providers"
for ns in Microsoft.Network Microsoft.Storage Microsoft.Compute; do
  state="$(azq provider show --namespace "$ns" --subscription "$SUBSCRIPTION" --query registrationState -o tsv)"
  if [[ "$state" == "Registered" ]]; then
    echo "$ns: already registered"
  else
    # --wait: registration is asynchronous, and creating a resource before it finishes fails.
    run az provider register --namespace "$ns" --subscription "$SUBSCRIPTION" --wait -o none \
      || { echo "Could not register $ns ($state). Ask a subscription owner to register it, then run this script again." >&2; exit 1; }
    if [[ "$DRY_RUN" -eq 1 ]]; then echo "$ns: would be registered (currently $state)"; else echo "$ns: registered (was $state)"; fi
  fi
done

echo "== Resource group"
if [[ "$(azq group exists --name "$RG" --subscription "$SUBSCRIPTION")" == "true" ]]; then
  echo "$RG already exists"
else
  run az group create --name "$RG" --location "$LOCATION" --subscription "$SUBSCRIPTION" \
    --tags usage=terraform-training managed-by=teacher-setup -o none
fi

echo "== Storage account"
EXISTING=0
if [[ "$(azq group exists --name "$RG" --subscription "$SUBSCRIPTION")" == "true" ]]; then
  EXISTING="$(azq storage account list --resource-group "$RG" --subscription "$SUBSCRIPTION" --query "length([?name=='$SA'])" -o tsv)"
fi
if [[ "$EXISTING" == "1" ]]; then
  echo "$SA already exists"
else
  run az storage account create --name "$SA" --resource-group "$RG" --location "$LOCATION" \
    --subscription "$SUBSCRIPTION" --sku Standard_LRS --kind StorageV2 \
    --min-tls-version TLS1_2 --allow-blob-public-access false --https-only true \
    --tags usage=terraform-training managed-by=teacher-setup -o none
fi
# Keep recoverable copies of the state files (re-applied on every run, harmless).
run az storage account blob-service-properties update --account-name "$SA" --resource-group "$RG" \
  --subscription "$SUBSCRIPTION" --enable-versioning true \
  --enable-delete-retention true --delete-retention-days 7 \
  --enable-container-delete-retention true --container-delete-retention-days 7 -o none

echo "== Container"
run az storage container create --name "$CONTAINER" --account-name "$SA" --auth-mode key \
  --subscription "$SUBSCRIPTION" -o none

cat <<EOF

Done. Give learners these values for configuration/<env>/backend.hcl
(each learner needs their own key, for example <initials>-dev.tfstate):

  resource_group_name  = "$RG"
  storage_account_name = "$SA"
  container_name       = "$CONTAINER"
  key                  = "<initials>-<env>.tfstate"

Learners also need Contributor on the subscription (or on a group you pre-create) and access to the storage account.
EOF
