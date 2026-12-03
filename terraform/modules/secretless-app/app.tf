# App Service that reaches Key Vault and Azure SQL with no secrets at all:
#   - one user-assigned identity per app and environment
#   - Key Vault references for third-party secrets, resolved with that identity
#   - Azure SQL with Entra-only authentication, the identity is a database user
#   - both behind private endpoints, reached through VNet integration
# Design: docs/adr/0010-secretless-app-service.md

locals {
  base = "${var.name}-${var.environment}"

  # Key Vault reference syntax. Without a version the app follows rotation.
  secret_settings = {
    for setting, secret in var.key_vault_secrets :
    setting => "@Microsoft.KeyVault(VaultName=${azurerm_key_vault.this.name};SecretName=${secret})"
  }

  # No password: the SQL client gets an Entra token for the identity.
  sql_connection_string = join(";", [
    "Server=tcp:${azurerm_mssql_server.this.fully_qualified_domain_name},1433",
    "Database=${azurerm_mssql_database.this.name}",
    "Authentication=Active Directory Managed Identity",
    "User Id=${azurerm_user_assigned_identity.app.client_id}",
    "Encrypt=True",
  ])
}

# User-assigned, not system-assigned: it exists before the app, so role
# assignments and the SQL user are in place when the app first starts, and it
# survives the app being recreated. docs/adr/0009-user-assigned-identities.md
resource "azurerm_user_assigned_identity" "app" {
  name                = "id-${local.base}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

resource "azurerm_service_plan" "this" {
  name                = "asp-${local.base}"
  location            = var.location
  resource_group_name = var.resource_group_name
  os_type             = "Linux"
  sku_name            = var.service_plan_sku
  tags                = var.tags
}

resource "azurerm_linux_web_app" "this" {
  name                = "app-${local.base}"
  location            = var.location
  resource_group_name = var.resource_group_name
  service_plan_id     = azurerm_service_plan.this.id
  tags                = var.tags

  https_only = true

  # No publishing credentials: deployments use Entra (az webapp deploy / OIDC).
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.app.id]
  }

  # Key Vault references resolve with this identity. Without it App Service
  # tries a system-assigned identity, which does not exist.
  key_vault_reference_identity_id = azurerm_user_assigned_identity.app.id

  # Outbound through the VNet: the vault and the database have public access
  # disabled, so every call must leave through the integration subnet.
  virtual_network_subnet_id = var.integration_subnet_id

  site_config {
    always_on                         = true
    ftps_state                        = "Disabled"
    http2_enabled                     = true
    minimum_tls_version               = "1.2"
    vnet_route_all_enabled            = true
    health_check_path                 = var.health_check_path
    health_check_eviction_time_in_min = 5

    # Recycle a worker that keeps returning 5xx instead of waiting for a page.
    auto_heal_setting {
      trigger {
        status_code {
          status_code_range = "500-599"
          count             = 20
          interval          = "00:01:00"
        }
      }

      action {
        action_type                    = "Recycle"
        minimum_process_execution_time = "00:05:00"
      }
    }

    # Pull from ACR with the same identity: no registry password.
    container_registry_use_managed_identity       = true
    container_registry_managed_identity_client_id = azurerm_user_assigned_identity.app.client_id

    application_stack {
      docker_image_name = var.container_image
    }
  }

  app_settings = merge(var.app_settings, local.secret_settings, {
    AZURE_CLIENT_ID       = azurerm_user_assigned_identity.app.client_id
    SQL_CONNECTION_STRING = local.sql_connection_string
  })

  # The identity needs its roles before the first start, or Key Vault
  # references show an error until the next restart.
  depends_on = [azurerm_role_assignment.key_vault_secrets_user]
}
