terraform {
  required_version = ">= 1.9"

  # State lives in Azure Blob (see labs/tfstate). Values come from backend.hcl at init time.
  backend "azurerm" {}
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id # pinned, so it can't land in another subscription
}
