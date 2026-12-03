# A complete example of terraform/modules/secretless-app with its own small
# network. In the platform, the VNet and DNS zones come from the network
# module and the hub; here they are inline so the example stands alone.
#
# After apply: hack/sql-grant.sh with the `grant` output, set the secret
# values in the vault, deploy the image.

locals {
  tags = {
    app           = "orders"
    environment   = "prod"
    "cost-center" = "CC-1234"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-orders-prod"
  location = var.location
  tags     = local.tags
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-orders-prod"
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "PerGB2018"
  retention_in_days   = 90
  tags                = local.tags
}

resource "azurerm_virtual_network" "this" {
  name                = "vnet-orders-prod"
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  address_space       = ["10.60.0.0/24"]
  tags                = local.tags
}

# Outbound VNet integration needs a subnet delegated to App Service.
resource "azurerm_subnet" "app_integration" {
  name                 = "snet-app-integration"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.60.0.0/26"]

  delegation {
    name = "app-service"

    service_delegation {
      name    = "Microsoft.Web/serverFarms"
      actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
    }
  }
}

resource "azurerm_subnet" "private_endpoints" {
  name                 = "snet-private-endpoints"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.60.0.64/27"]
}

# In a hub-spoke setup these zones live once in the hub, linked to every
# spoke; a second copy here would split DNS.
resource "azurerm_private_dns_zone" "this" {
  for_each = {
    key_vault = "privatelink.vaultcore.azure.net"
    sql       = "privatelink.database.windows.net"
  }

  name                = each.value
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "this" {
  for_each = azurerm_private_dns_zone.this

  name                 = "link-${each.key}"
  private_dns_zone_id  = each.value.id
  virtual_network_id   = azurerm_virtual_network.this.id
  registration_enabled = false
  tags                 = local.tags
}

module "orders" {
  source = "../../terraform/modules/secretless-app"

  name                = "orders"
  environment         = "prod"
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  tenant_id           = var.tenant_id
  container_image     = var.container_image
  sql_admin_group     = var.sql_admin_group
  tags                = local.tags

  integration_subnet_id      = azurerm_subnet.app_integration.id
  private_endpoint_subnet_id = azurerm_subnet.private_endpoints.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  # Taken from the links, not the zones: the endpoints are created only once
  # the zones are linked, so their records resolve from the VNet immediately.
  private_dns_zone_ids = {
    key_vault = azurerm_private_dns_zone_virtual_network_link.this["key_vault"].private_dns_zone_id
    sql       = azurerm_private_dns_zone_virtual_network_link.this["sql"].private_dns_zone_id
  }

  key_vault_secrets = {
    PAYMENTS_API_KEY = "payments-api-key"
  }

  app_settings = {
    ASPNETCORE_ENVIRONMENT = "Production"
  }
}
