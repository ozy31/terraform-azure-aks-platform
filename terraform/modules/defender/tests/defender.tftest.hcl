# Runs without Azure credentials: the provider is mocked.
mock_provider "azurerm" {}

variables {
  security_contact_email = "platform-oncall@example.co.uk"
}

run "containers_and_posture_are_covered" {
  command = apply

  assert {
    condition     = alltrue([for t in ["CloudPosture", "Containers", "KeyVaults", "Arm"] : contains(output.enabled_plans, t)])
    error_message = "Posture, containers, Key Vault and ARM must always be covered."
  }

  assert {
    condition     = alltrue([for p in azurerm_security_center_subscription_pricing.this : p.tier == "Standard"])
    error_message = "Every listed plan must be on the Standard (paid) tier; Free is posture only."
  }

  assert {
    condition     = contains([for e in azurerm_security_center_subscription_pricing.this["Containers"].extension : e.name], "ContainerSensor")
    error_message = "Runtime threat detection on AKS needs the container sensor."
  }
}

run "alerts_reach_a_team" {
  command = apply

  assert {
    condition     = azurerm_security_center_contact.this.alert_notifications
    error_message = "High-severity alerts must be sent to the security contact."
  }
}

run "contact_must_be_an_email" {
  command = plan

  variables {
    security_contact_email = "platform team"
  }

  expect_failures = [var.security_contact_email]
}
