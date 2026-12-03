variable "plans" {
  description = <<-EOT
    Defender for Cloud plans to enable on the subscription (the provider's),
    keyed by resource type. Each plan can take a sub-plan and extensions.
  EOT
  type = map(object({
    subplan    = optional(string)
    extensions = optional(list(string), [])
  }))
  default = {
    # Posture: attack paths, agentless scanning, registry image findings.
    CloudPosture = {
      extensions = [
        "AgentlessDiscoveryForKubernetes",
        "ContainerRegistriesVulnerabilityAssessments",
        "SensitiveDataDiscovery",
      ]
    }
    # AKS runtime threats (sensor) and ACR image vulnerabilities.
    Containers = {
      extensions = [
        "AgentlessDiscoveryForKubernetes",
        "ContainerRegistriesVulnerabilityAssessments",
        "ContainerSensor",
      ]
    }
    # Unusual secret access, e.g. a workload identity reading many vaults.
    KeyVaults = { subplan = "PerKeyVault" }
    # Suspicious control-plane operations across the subscription.
    Arm             = { subplan = "PerSubscription" }
    SqlServers      = {}
    StorageAccounts = { subplan = "DefenderForStorageV2" }
  }
}

variable "security_contact_email" {
  description = "Where Defender sends high-severity alerts: a team mailbox or the on-call alias, not a person."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.security_contact_email))
    error_message = "security_contact_email must be an email address."
  }
}
