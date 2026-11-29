variable "name" {
  description = "Node pool name (Linux: lowercase letters/numbers, max 12 chars)."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{0,11}$", var.name))
    error_message = "Name must be lowercase alphanumeric, start with a letter, max 12 chars."
  }
}

variable "cluster_id" {
  description = "Resource ID of the existing AKS cluster."
  type        = string
}

variable "vm_size" {
  type    = string
  default = "Standard_D4s_v5"
}

variable "min_count" {
  type    = number
  default = 1
}

variable "max_count" {
  type    = number
  default = 3
  validation {
    condition     = var.max_count >= 1
    error_message = "max_count must be at least 1."
  }
}

variable "zones" {
  type    = list(string)
  default = ["1", "2", "3"]
}

variable "spot" {
  description = "Use Spot VMs (cheap, can be evicted)."
  type        = bool
  default     = false
}

variable "spot_max_price" {
  description = "-1 = pay up to the on-demand price, never evicted for price."
  type        = number
  default     = -1
}

variable "labels" {
  type    = map(string)
  default = {}
}

variable "taints" {
  description = "e.g. [\"team=payments:NoSchedule\"]"
  type        = list(string)
  default     = []
}

variable "vnet_subnet_id" {
  description = "Optional: put the pool in a specific subnet."
  type        = string
  default     = null
}

variable "tags" {
  type    = map(string)
  default = {}
}
