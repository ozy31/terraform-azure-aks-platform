# 0010. Secretless App Service: Key Vault references and Entra-only Azure SQL

Status: accepted

## Context

Teams that run on App Service instead of AKS still need a database and
third-party API keys. The usual setup puts a SQL connection string with a
password in app settings or a pipeline variable: it is copied into several
places, rotation is manual, and a leak gives direct database access.

## Decision

`terraform/modules/secretless-app`:

- **Identity:** one user-assigned identity per app and environment (ADR 0009).
- **Database:** Azure SQL with **Entra-only authentication**. The server admin
  is an Entra group; the app's identity is a contained database user with
  `db_datareader` and `db_datawriter` only. The connection string uses
  `Authentication=Active Directory Managed Identity` and has no password.
- **Other secrets:** Key Vault (Azure RBAC, purge protection) with
  **Key Vault references** in app settings, resolved with the app's identity
  (`key_vault_reference_identity_id`). The identity has Key Vault Secrets User
  on its own vault only. References carry no version, so rotation is picked up.
- **Network:** public access disabled on the vault and the server; private
  endpoints with the `privatelink` zones; the app's outbound traffic goes
  through VNet integration with route-all.
- **Audit:** Key Vault `AuditEvent` and SQL `SQLSecurityAuditEvents` go to
  Log Analytics.
- **Guardrail:** Azure Policy denies public network access to Key Vault and
  SQL across the subscription (ADR 0007).

## Consequences

- No database password exists, so there is nothing to rotate or leak for SQL.
- The database user is created by `hack/sql-grant.sh`, not by Terraform: the
  azurerm provider manages the server, not users inside the database. The
  script is idempotent and must run from inside the VNet, because the server
  has no public endpoint.
- Key Vault references refresh about once a day, or on restart. An urgent
  rotation needs a restart of the app.
- Without route-all, the app calls the vault's public endpoint, which is
  closed, and references show an error. The module test checks this setting.
- Local development needs an Entra login with access to a dev database
  (`Active Directory Default` in the connection string).

## Alternatives

- **A password in Key Vault.** Better than app settings, but the password
  still exists, needs rotation, and works from anywhere it leaks to.
- **A SQL provider in Terraform to create users.** Puts database access in
  the Terraform run and its state; we keep it in a small, reviewable script.
