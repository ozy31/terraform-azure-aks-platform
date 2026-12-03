output "app_name" {
  description = "Web app name."
  value       = azurerm_linux_web_app.this.name
}

output "identity" {
  description = "The app's user-assigned identity. name is the database user to create with sql/grant-app-user.sql."
  value = {
    id           = azurerm_user_assigned_identity.app.id
    name         = azurerm_user_assigned_identity.app.name
    client_id    = azurerm_user_assigned_identity.app.client_id
    principal_id = azurerm_user_assigned_identity.app.principal_id
  }
}

output "key_vault_uri" {
  description = "Vault URI. Secret values are set here by the team, not by Terraform."
  value       = azurerm_key_vault.this.vault_uri
}

output "sql" {
  description = "Server FQDN and database name for the grant script."
  value = {
    server   = azurerm_mssql_server.this.fully_qualified_domain_name
    database = azurerm_mssql_database.this.name
  }
}
