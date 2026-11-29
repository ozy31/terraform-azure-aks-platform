locals {
  # AKS adds this taint to every Spot pool by itself. Declaring it avoids a diff on every plan.
  spot_taint = "kubernetes.azure.com/scalesetpriority=spot:NoSchedule"
  taints     = var.spot ? distinct(concat(var.taints, [local.spot_taint])) : var.taints
}

resource "azurerm_kubernetes_cluster_node_pool" "this" {
  name                  = var.name
  kubernetes_cluster_id = var.cluster_id
  mode                  = "User"
  vm_size               = var.vm_size
  zones                 = var.zones
  vnet_subnet_id        = var.vnet_subnet_id

  auto_scaling_enabled = true
  min_count            = var.min_count
  max_count            = var.max_count

  priority        = var.spot ? "Spot" : "Regular"
  eviction_policy = var.spot ? "Delete" : null
  spot_max_price  = var.spot ? var.spot_max_price : null

  node_labels = var.labels
  node_taints = local.taints

  upgrade_settings {
    max_surge = "10%" # API default; set explicitly so plans stay clean
  }

  tags = var.tags

  lifecycle {
    # The cluster autoscaler owns the node count.
    ignore_changes = [node_count]

    precondition {
      condition     = var.min_count <= var.max_count
      error_message = "min_count must be <= max_count."
    }
  }
}
