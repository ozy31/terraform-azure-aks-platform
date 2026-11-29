#!/usr/bin/env bash
# Run this in a second terminal while `terraform plan` or `apply` is running.
# The azurerm backend locks state by taking a lease on the blob (no DynamoDB-style table).
# The lock details are stored in the blob metadata, base64 encoded.
# Portal: <account> -> Containers -> <container> -> <blob> -> Lease state.
#   ./03-watch-lock.sh rg-lab-aks/aks.tfstate
source "$(dirname "$0")/../lib.sh"; source "$(dirname "$0")/.env"
blob="${1:?usage: $0 <state blob key>}"
az storage blob show --account-name "$TFSTATE_SA" -c "$TFSTATE_CONTAINER" -n "$blob" --auth-mode login \
  --query "{lease:properties.lease.status, state:properties.lease.state}" -o table
lock=$(az storage blob show --account-name "$TFSTATE_SA" -c "$TFSTATE_CONTAINER" -n "$blob" --auth-mode login \
  --query "metadata.terraformlockid || metadata.Terraformlockid" -o tsv)
if [[ -n "$lock" && "$lock" != "None" ]]; then
  step "lock info (who, operation, ID for force-unlock)"
  echo "$lock" | base64 --decode; echo
else
  echo "no lock held"
fi
