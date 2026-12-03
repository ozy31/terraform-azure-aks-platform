# 0009. User-assigned managed identities for workloads and apps

Status: accepted

## Context

Every workload that talks to Azure needs an identity: AKS workloads through
workload identity, App Services reading Key Vault and Azure SQL, the platform
controllers. Azure offers two kinds of managed identity.

| | System-assigned | User-assigned |
|---|---|---|
| Lifecycle | Created with the resource, deleted with it | A resource of its own |
| Sharing | One resource | Can be attached to several |
| Role assignments | Only after the resource exists | Before the resource exists |
| Federated credentials | Not supported | Supported (AKS workload identity, GitHub OIDC) |

## Decision

Use **user-assigned identities**, one per application and environment:

- `modules/tenant` and `modules/platform-identities` (AKS workloads),
- `modules/secretless-app` (App Service),
- the AKS control-plane and kubelet identities (`modules/aks`).

## Consequences

- Role assignments, the Key Vault role and the SQL database user exist before
  the app first starts, so there is no window where Key Vault references or
  the database login fail, and no wait for RBAC propagation after deploy.
- Recreating an app (a SKU change, a rename) keeps its identity, so its roles
  and its database user survive.
- Workload identity and GitHub OIDC need federated credentials, which only
  user-assigned identities support, so there is one model everywhere.
- One more resource per app to manage, and a temptation to share one identity
  between apps. The modules create one per app and environment, so a leaked
  token reaches one app's vault and database only.
- A single App Service that only reads one vault would work fine with a
  system-assigned identity; we accept slightly more code for one pattern.
