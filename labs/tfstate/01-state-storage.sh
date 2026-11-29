#!/usr/bin/env bash
# A dedicated storage account for Terraform state (AWS: an S3 bucket for state).
# State holds every attribute in plain text, so the account is treated as sensitive:
#   --allow-shared-key-access false : no account keys, Entra ID only
#   versioning + soft delete        : a broken or deleted state can be restored
# Portal: rg-lab-core -> <account> -> Data management -> Data protection.
source "$(dirname "$0")/../lib.sh"; source "$(dirname "$0")/.env"; RG=rg-lab-core
step "storage account $TFSTATE_SA"
az storage account create -g $RG -n "$TFSTATE_SA" -l "$LOCATION" \
  --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 \
  --allow-blob-public-access false --allow-shared-key-access false -o none
step "versioning + 7 days soft delete"
az storage account blob-service-properties update -g $RG -n "$TFSTATE_SA" \
  --enable-versioning true --enable-delete-retention true --delete-retention-days 7 -o none
az storage account show -g $RG -n "$TFSTATE_SA" --query "{name:name, sharedKey:allowSharedKeyAccess, publicBlob:allowBlobPublicAccess}" -o table
