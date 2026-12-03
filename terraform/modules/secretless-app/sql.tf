# Entra-only: SQL logins and passwords are disabled on the server. The admin
# is a group; the app's identity becomes a contained database user through
# sql/grant-app-user.sql (Terraform's azurerm provider cannot create it).
resource "azurerm_mssql_server" "this" {
  name                          = "sql-${local.base}"
  location                      = var.location
  resource_group_name           = var.resource_group_name
  version                       = "12.0"
  minimum_tls_version           = "1.2"
  public_network_access_enabled = false
  tags                          = var.tags

  azuread_administrator {
    login_username              = var.sql_admin_group.display_name
    object_id                   = var.sql_admin_group.object_id
    tenant_id                   = var.tenant_id
    azuread_authentication_only = true
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_mssql_database" "this" {
  name      = var.name
  server_id = azurerm_mssql_server.this.id
  sku_name  = var.database_sku
  tags      = var.tags

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_private_endpoint" "sql" {
  name                = "pe-sql-${local.base}"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.private_endpoint_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "sql-${local.base}"
    private_connection_resource_id = azurerm_mssql_server.this.id
    subresource_names              = ["sqlServer"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "sql"
    private_dns_zone_ids = [var.private_dns_zone_ids.sql]
  }
}

# SQL auditing to Azure Monitor: every login and query by the app identity and
# by admins lands in Log Analytics (SQLSecurityAuditEvents), next to the vault
# audit events.
resource "azurerm_mssql_server_extended_auditing_policy" "this" {
  server_id              = azurerm_mssql_server.this.id
  log_monitoring_enabled = true
}

resource "azurerm_monitor_diagnostic_setting" "sql_audit" {
  name                       = "audit-to-log-analytics"
  target_resource_id         = "${azurerm_mssql_server.this.id}/databases/master"
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "SQLSecurityAuditEvents"
  }

  depends_on = [azurerm_mssql_server_extended_auditing_policy.this]
}
