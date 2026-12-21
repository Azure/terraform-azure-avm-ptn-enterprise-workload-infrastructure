variable "subscriptions" {
  type        = map(string)
  default     = {}
  description = "Draft subscription alias-to-GUID catalog. Keys are stable aliases used by resource_groups[*].subscription_key. Does not create subscriptions or configure provider aliases."
  nullable    = false

  validation {
    condition = alltrue([
      for alias, id in var.subscriptions :
      trimspace(alias) != "" && can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", id))
    ])
    error_message = "subscriptions must map non-empty aliases to subscription GUIDs, not ARM resource IDs."
  }
}
