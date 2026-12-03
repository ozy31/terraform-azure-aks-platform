# Runbook: Terraform state

State for `terraform/envs/prod` lives in the storage account created by
`terraform/bootstrap/github-oidc`: Entra ID only (no account keys), blob
versioning and soft delete on, a `CanNotDelete` lock, and the change feed
recording every write. Only the apply identity can write; plan reads.

Set these once per incident:

```bash
ACCOUNT=stplattfstate0001
CONTAINER=tfstate
KEY=prod-uksouth.tfstate
```

## First, always

1. **Stop the writers.** Disable the `terraform` workflow (or the Azure DevOps
   pipeline) so nothing applies on top of a bad state:
   `gh workflow disable terraform`.
2. **Take a copy of what is there now**, even if it looks broken:
   `terraform -chdir=terraform/envs/prod state pull > "state-$(date +%Y%m%d-%H%M).tfstate"`.
   If `state pull` fails, download the blob directly (below).

## The state file is corrupted or was overwritten

Symptoms: `init` or `plan` fails to parse state, or `plan` suddenly wants to
create resources that exist.

1. List the versions of the blob, newest first:

   ```bash
   az storage blob list --account-name "$ACCOUNT" --container-name "$CONTAINER" \
     --prefix "$KEY" --include v --auth-mode login \
     --query "reverse(sort_by([?name=='$KEY'], &properties.lastModified))[].{version:versionId, modified:properties.lastModified, current:isCurrentVersion}" -o table
   ```

2. Download the last version from before the problem and check it parses:

   ```bash
   az storage blob download --account-name "$ACCOUNT" --container-name "$CONTAINER" \
     --name "$KEY" --version-id "<versionId>" --file restored.tfstate --auth-mode login
   jq '.serial, .lineage, (.resources | length)' restored.tfstate
   ```

3. Put it back as the current version. Uploading over the blob avoids
   `terraform state push` refusing an older serial; the broken version is kept
   as a previous version, so this is reversible:

   ```bash
   az storage blob upload --account-name "$ACCOUNT" --container-name "$CONTAINER" \
     --name "$KEY" --file restored.tfstate --overwrite --auth-mode login
   ```

4. `terraform plan`. Expect either no changes or only the changes made after
   that version was written. Anything else: stop and compare with the copy
   from "First, always".

## The state file was deleted

Soft delete keeps it for 30 days:

```bash
az storage blob undelete --account-name "$ACCOUNT" --container-name "$CONTAINER" \
  --name "$KEY" --auth-mode login
```

Then continue with step 4 above.

## Resources exist in Azure but not in state

After a partial restore, or for something created by hand: add `import`
blocks with the Azure resource IDs, let Terraform draft the code, and repeat
until the plan is clean.

```bash
terraform -chdir=terraform/envs/prod plan -generate-config-out=generated.tf
```

Review `generated.tf`, move what is useful into the real files, delete the
rest, and merge it through a normal pull request. Entries that should no
longer be managed: a `removed` block with `lifecycle { destroy = false }`.

## The state is locked and nothing is running

The lock is a lease on the blob. Check that no workflow run is in progress,
then read who holds it from the error message (`ID`, `Who`, `Created`).

```bash
az storage blob show --account-name "$ACCOUNT" --container-name "$CONTAINER" \
  --name "$KEY" --auth-mode login --query properties.lease
terraform -chdir=terraform/envs/prod force-unlock <LOCK_ID>
```

Never force-unlock while a run is still applying: two writers will corrupt
the state.

## A secret ended up in state

State is plain text: `sensitive = true` hides a value from CLI output only.

1. Rotate the secret first. Assume anyone with read access to state has it.
2. Remove the reason it was stored: use a managed identity instead of a
   password, or an ephemeral resource / write-only argument.
3. Old blob versions still contain it. Delete those versions once the rotated
   value is applied, and review who had `Storage Blob Data Reader`.

## The drift workflow opened an issue

`.github/workflows/drift.yml` runs `plan -detailed-exitcode` every weekday
and opens an issue when it exits with 2.

1. Read the plan in the issue: what changed and in which resource.
2. Find who and why in the Activity Log for that resource.
3. Decide: **revert** (re-run the `terraform` workflow on `main`) or
   **codify** (a pull request that makes the code match the change).
4. Close the issue with a link to the run or the pull request.

If changes keep coming from the portal, the fix is access, not Terraform:
remove standing write roles and route emergency access through PIM.
