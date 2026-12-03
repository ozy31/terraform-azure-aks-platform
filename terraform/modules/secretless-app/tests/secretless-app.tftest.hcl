# Runs without Azure credentials: the provider is mocked.
mock_provider "azurerm" {
  mock_resource "azurerm_user_assigned_identity" {
    defaults = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-orders-prod"
      client_id    = "11111111-1111-1111-1111-111111111111"
      principal_id = "22222222-2222-2222-2222-222222222222"
    }
  }

  mock_resource "azurerm_service_plan" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.Web/serverFarms/asp-orders-prod"
    }
  }

  mock_resource "azurerm_key_vault" {
    defaults = {
      id        = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.KeyVault/vaults/kv-ordersprod"
      vault_uri = "https://kv-ordersprod.vault.azure.net/"
    }
  }

  mock_resource "azurerm_mssql_server" {
    defaults = {
      id                          = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-orders-prod/providers/Microsoft.Sql/servers/sql-orders-prod"
      fully_qualified_domain_name = "sql-orders-prod.database.windows.net"
    }
  }
}

variables {
  name                       = "orders"
  environment                = "prod"
  location                   = "uksouth"
  resource_group_name        = "rg-orders-prod"
  tenant_id                  = "33333333-3333-3333-3333-333333333333"
  container_image            = "acrplatform.azurecr.io/orders:1.4.2"
  integration_subnet_id      = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-net/providers/Microsoft.Network/virtualNetworks/vnet/subnets/app-integration"
  private_endpoint_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-net/providers/Microsoft.Network/virtualNetworks/vnet/subnets/private-endpoints"
  log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-mon/providers/Microsoft.OperationalInsights/workspaces/log-platform"
  private_dns_zone_ids = {
    key_vault = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-net/providers/Microsoft.Network/privateDnsZones/privatelink.vaultcore.azure.net"
    sql       = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-net/providers/Microsoft.Network/privateDnsZones/privatelink.database.windows.net"
  }
  sql_admin_group = {
    display_name = "sql-admins-orders-prod"
    object_id    = "44444444-4444-4444-4444-444444444444"
  }
  key_vault_secrets = {
    PAYMENTS_API_KEY = "payments-api-key"
  }
}

run "no_password_anywhere" {
  command = apply

  assert {
    condition     = azurerm_mssql_server.this.azuread_administrator[0].azuread_authentication_only
    error_message = "SQL logins must be disabled: Entra-only authentication."
  }

  assert {
    condition     = strcontains(azurerm_linux_web_app.this.app_settings["SQL_CONNECTION_STRING"], "Authentication=Active Directory Managed Identity")
    error_message = "The app must connect to SQL with its managed identity."
  }

  assert {
    condition     = !can(regex("(?i)password|pwd=", azurerm_linux_web_app.this.app_settings["SQL_CONNECTION_STRING"]))
    error_message = "The connection string must not contain a password."
  }

  assert {
    condition     = azurerm_linux_web_app.this.app_settings["PAYMENTS_API_KEY"] == "@Microsoft.KeyVault(VaultName=kv-ordersprod;SecretName=payments-api-key)"
    error_message = "Third-party secrets must be Key Vault references without a version, so rotation is picked up."
  }
}

run "the_app_uses_its_own_user_assigned_identity" {
  command = apply

  assert {
    condition     = azurerm_linux_web_app.this.identity[0].type == "UserAssigned"
    error_message = "The app should use a user-assigned identity only."
  }

  assert {
    condition     = azurerm_linux_web_app.this.key_vault_reference_identity_id == azurerm_user_assigned_identity.app.id
    error_message = "Key Vault references must resolve with the user-assigned identity."
  }

  assert {
    condition     = azurerm_role_assignment.key_vault_secrets_user.role_definition_name == "Key Vault Secrets User" && azurerm_role_assignment.key_vault_secrets_user.scope == azurerm_key_vault.this.id
    error_message = "The identity may only read secrets, and only in its own vault."
  }

  assert {
    condition     = azurerm_key_vault.this.rbac_authorization_enabled
    error_message = "The vault must use Azure RBAC, not access policies."
  }
}

run "everything_is_private" {
  command = apply

  assert {
    condition     = !azurerm_key_vault.this.public_network_access_enabled && !azurerm_mssql_server.this.public_network_access_enabled
    error_message = "Key Vault and SQL must not be reachable from the internet."
  }

  assert {
    condition     = azurerm_private_endpoint.key_vault.private_service_connection[0].subresource_names == tolist(["vault"]) && azurerm_private_endpoint.sql.private_service_connection[0].subresource_names == tolist(["sqlServer"])
    error_message = "Each service needs a private endpoint on the right sub-resource."
  }

  assert {
    condition     = azurerm_linux_web_app.this.site_config[0].vnet_route_all_enabled
    error_message = "Without route-all, calls to the private endpoints leave through the public outbound path and fail."
  }

  assert {
    condition     = azurerm_linux_web_app.this.https_only && azurerm_linux_web_app.this.site_config[0].ftps_state == "Disabled"
    error_message = "HTTPS only, no FTP."
  }
}

run "names_are_validated" {
  command = plan

  variables {
    name = "Orders_API"
  }

  expect_failures = [var.name]
}
