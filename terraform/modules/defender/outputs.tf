output "enabled_plans" {
  description = "Resource types with Defender enabled."
  value       = sort(keys(azurerm_security_center_subscription_pricing.this))
}
