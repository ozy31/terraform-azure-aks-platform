variable "name" {
  description = "Application name, e.g. \"orders\". Used in every resource name."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,18}[a-z0-9]$", var.name))
    error_message = "name must be 3-20 lowercase letters, digits or hyphens."
  }
}

variable "environment" {
  description = "Environment short name, e.g. \"prod\"."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for the app, its vault and its database."
  type        = string
}

variable "tenant_id" {
  description = "Microsoft Entra tenant ID (for the Key Vault)."
  type        = string
}

variable "integration_subnet_id" {
  description = "Subnet delegated to Microsoft.Web/serverFarms for outbound VNet integration."
  type        = string
}

variable "private_endpoint_subnet_id" {
  description = "Subnet for the Key Vault and SQL private endpoints."
  type        = string
}

variable "private_dns_zone_ids" {
  description = "Private DNS zone IDs for privatelink.vaultcore.azure.net (key_vault) and privatelink.database.windows.net (sql), linked to the VNet the app integrates with."
  type = object({
    key_vault = string
    sql       = string
  })
}

variable "sql_admin_group" {
  description = "Entra group that administers the SQL server. A group, so admins change without a Terraform run."
  type = object({
    display_name = string
    object_id    = string
  })
}

variable "log_analytics_workspace_id" {
  description = "Workspace for Key Vault audit events and SQL auditing."
  type        = string
}

variable "service_plan_sku" {
  description = "App Service plan SKU. VNet integration needs Basic or higher; P*v3 for zone redundancy."
  type        = string
  default     = "P1v3"
}

variable "health_check_path" {
  description = "Path App Service probes; unhealthy instances are taken out of rotation."
  type        = string
  default     = "/healthz"
}

variable "database_sku" {
  description = "Azure SQL Database SKU."
  type        = string
  default     = "S1"
}

variable "container_image" {
  description = "Container image the app runs, e.g. \"myacr.azurecr.io/orders:1.4.2\"."
  type        = string
}

variable "key_vault_secrets" {
  description = "Secrets the app reads from its Key Vault, as app setting name => secret name. Values are set in the vault, never in Terraform."
  type        = map(string)
  default     = {}
}

variable "app_settings" {
  description = "Plain, non-secret app settings."
  type        = map(string)
  default     = {}
}

variable "tags" {
  description = "Tags applied to every resource."
  type        = map(string)
  default     = {}
}
