#!/usr/bin/env bash
# Reading and writing blobs needs a DATA role. Owner or Contributor on the account is
# management-plane only and is not enough once shared keys are off.
# A pipeline would get the same role through its OIDC identity, scoped to this container.
# Portal: <account> -> Access control (IAM) -> Role assignments.
source "$(dirname "$0")/../lib.sh"; source "$(dirname "$0")/.env"; RG=rg-lab-core
me=$(az ad signed-in-user show --query id -o tsv)
scope=$(az storage account show -g $RG -n "$TFSTATE_SA" --query id -o tsv)
step "Storage Blob Data Contributor for me"
az role assignment create --assignee-object-id "$me" --assignee-principal-type User \
  --role "Storage Blob Data Contributor" --scope "$scope" -o none
step "waiting for the role to propagate"
sleep 30
step "container $TFSTATE_CONTAINER"
az storage container create --account-name "$TFSTATE_SA" -n "$TFSTATE_CONTAINER" --auth-mode login -o none
az storage container list --account-name "$TFSTATE_SA" --auth-mode login --query "[].name" -o tsv
