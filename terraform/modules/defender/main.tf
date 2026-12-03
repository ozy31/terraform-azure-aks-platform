# Defender for Cloud on the platform subscription: posture (secure score,
# regulatory compliance, attack paths) plus threat protection for the
# resource types the platform runs. Findings are routed like any other alert;
# recommendations that keep coming back become Azure Policy (modules/policy).

resource "azurerm_security_center_subscription_pricing" "this" {
  for_each = var.plans

  resource_type = each.key
  tier          = "Standard"
  subplan       = each.value.subplan

  dynamic "extension" {
    for_each = toset(each.value.extensions)

    content {
      name = extension.value
    }
  }
}

resource "azurerm_security_center_contact" "this" {
  name                = "platform-security"
  email               = var.security_contact_email
  alert_notifications = true
  alerts_to_admins    = true
}
