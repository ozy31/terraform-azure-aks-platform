# Terraform state in Azure Blob

Moving a local `terraform.tfstate` into a storage account, and watching the lock work.

| Step | What happens | AWS equivalent |
|---|---|---|
| `01-state-storage.sh` | dedicated account, shared keys off, versioning + soft delete | S3 bucket with versioning |
| `02-data-role-and-container.sh` | `Storage Blob Data Contributor` and the `tfstate` container | bucket policy / IAM role |
| `backend.hcl` | partial backend config, one `key` per environment and stack | `backend "s3"` |
| `03-watch-lock.sh` | the blob lease is the lock, metadata says who holds it | DynamoDB table or S3 native lock |

## Migrate an existing local state

```bash
cp tfstate/.env.example tfstate/.env           # pick a unique account name
./tfstate/01-state-storage.sh && ./tfstate/02-data-role-and-container.sh
cp tfstate/backend.hcl.example tfstate/backend.hcl
cd aks/terraform
terraform init -migrate-state -backend-config=../../tfstate/backend.hcl
```

Terraform copies the state into the blob and empties the local file, which can then be
deleted. A plan afterwards reads and locks the remote copy.

## The lock

While a plan runs, the blob shows `Lease state: Leased`, and its metadata holds the lock:

```json
{"ID":"e48352a3-…","Operation":"OperationTypePlan","Who":"user@laptop","Version":"1.15.5","Created":"…"}
```

If a pipeline dies mid-apply the lease stays. Check the `Who` and `Operation` first, make
sure that run is really gone, then:

```bash
terraform force-unlock <ID>
terraform plan    # a half-finished apply can leave state and reality apart
```

Breaking the lease in the portal does the same thing, with the same risk if the run is still alive.
Prevent it in CI with one concurrent run per environment (`concurrency:` in GitHub Actions).
