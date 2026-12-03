output "grant" {
  description = "Arguments for hack/sql-grant.sh."
  value       = "hack/sql-grant.sh ${module.orders.sql.server} ${module.orders.sql.database} ${module.orders.identity.name}"
}

output "key_vault_uri" {
  description = "Set the secret values here (az keyvault secret set), not in Terraform."
  value       = module.orders.key_vault_uri
}
