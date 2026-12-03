variable "subscription_id" {
  description = "Subscription to deploy the example into."
  type        = string
}

variable "tenant_id" {
  description = "Microsoft Entra tenant ID."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
  default     = "uksouth"
}

variable "sql_admin_group" {
  description = "Entra group that administers the SQL server."
  type = object({
    display_name = string
    object_id    = string
  })
}

variable "container_image" {
  description = "Image the app runs."
  type        = string
}
