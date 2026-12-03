# Runs without Azure or Entra credentials: both providers are mocked.
mock_provider "azurerm" {
  mock_data "azurerm_subscription" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000"
    }
  }

  mock_data "azurerm_role_definition" {
    defaults = {
      role_definition_id = "11111111-1111-1111-1111-111111111111"
    }
  }

  mock_resource "azurerm_storage_account" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-plat-tfstate/providers/Microsoft.Storage/storageAccounts/stplattfstate0001"
    }
  }

  mock_resource "azurerm_storage_container" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-plat-tfstate/providers/Microsoft.Storage/storageAccounts/stplattfstate0001/blobServices/default/containers/tfstate"
    }
  }
}

mock_provider "azuread" {
  mock_resource "azuread_application" {
    defaults = {
      id        = "/applications/22222222-2222-2222-2222-222222222222"
      client_id = "33333333-3333-3333-3333-333333333333"
    }
  }

  mock_resource "azuread_service_principal" {
    defaults = {
      object_id = "44444444-4444-4444-4444-444444444444"
    }
  }
}

variables {
  subscription_id            = "00000000-0000-0000-0000-000000000000"
  entra_tenant_id            = "55555555-5555-5555-5555-555555555555"
  state_storage_account_name = "stplattfstate0001"
}

run "state_is_keyless_versioned_and_locked" {
  command = apply

  assert {
    condition     = azurerm_storage_account.state.shared_access_key_enabled == false
    error_message = "State must be reachable with Entra ID only, never with account keys."
  }

  assert {
    condition     = azurerm_storage_account.state.blob_properties[0].versioning_enabled
    error_message = "Versioning is the recovery path for a corrupted state file."
  }

  assert {
    condition     = azurerm_management_lock.state.lock_level == "CanNotDelete"
    error_message = "The state account needs a delete lock."
  }
}

run "plan_reads_state_apply_writes_it" {
  command = apply

  assert {
    condition     = azurerm_role_assignment.state["plan"].role_definition_name == "Storage Blob Data Reader"
    error_message = "The plan identity must not be able to write state."
  }

  assert {
    condition     = azurerm_role_assignment.state["apply"].role_definition_name == "Storage Blob Data Contributor"
    error_message = "The apply identity needs to take the lease and write state."
  }

  assert {
    condition     = endswith(azurerm_role_assignment.state["apply"].scope, "/containers/tfstate")
    error_message = "State access is scoped to the container, not the account or subscription."
  }
}

run "pull_requests_get_plan_environments_get_apply" {
  command = apply

  assert {
    condition     = azuread_application_federated_identity_credential.github["plan/pull-request"].subject == "repo:ozy31/terraform-azure-aks-platform:pull_request"
    error_message = "Only pull requests should map to the plan identity."
  }

  assert {
    condition     = azuread_application_federated_identity_credential.github["apply/env-prod"].subject == "repo:ozy31/terraform-azure-aks-platform:environment:prod"
    error_message = "Apply must be bound to the protected prod environment."
  }

  assert {
    condition     = length(azurerm_role_assignment.apply_rbac_admin.condition) > 0
    error_message = "The apply identity may only assign the platform's own roles."
  }
}
