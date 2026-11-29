variable "subscription_id" {
  type = string
}

variable "cluster_id" {
  description = "Resource ID of the existing AKS cluster."
  type        = string
}

locals {
  teams = yamldecode(file("${path.module}/teams.yaml"))
}

# for_each, not count: removing a team from the middle must not shift and recreate the others.
module "pool" {
  source   = "./modules/aks-user-pool"
  for_each = local.teams

  name       = each.key
  cluster_id = var.cluster_id
  vm_size    = each.value.vm_size
  min_count  = each.value.min
  max_count  = each.value.max
  spot       = try(each.value.spot, false)

  labels = { team = each.key }
  taints = ["team=${each.key}:NoSchedule"]
  tags   = { team = each.key }
}

output "pool_ids" {
  value = { for k, m in module.pool : k => m.id }
}
