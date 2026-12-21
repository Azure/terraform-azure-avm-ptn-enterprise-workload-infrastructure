variable "ddos_protection_plans" {
  type = map(object({
    creation_enabled     = optional(bool, true)
    is_existing_resource = optional(bool, false)
    location             = optional(string, "")
    lock_key             = optional(string, "")
    name                 = optional(string, "")
    resource_group_key   = optional(string, "")
    tags                 = optional(map(string))
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft DDoS Network Protection plans selected by virtual_networks/public_ip_addresses through ddos_protection_plan_key.
creation_enabled combines with enabled_resources.ddos_protection_plans. is_existing_resource=true requires creation_enabled=false, an explicit name, and a known resource_group_key, regardless of creation gates.
Managed plans may use the family naming template. location falls back to root location; supplied tags replace root tags.
Associations belong to the managed VNet/public-IP owner, not the plan. Referencing a plan never authorizes changes to an unmanaged consumer.
Disabled non-existing entries are unavailable. Changing ownership flags is not a state-preserving handoff.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.ddos_protection_plans : value == null ? false :
      trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled) &&
      (value.is_existing_resource ?
        lookup(var.resource_groups, value.resource_group_key, null) != null && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "ddos_protection_plans", false) ||
      lookup(var.resource_groups, value.resource_group_key, null) != null)
    ])
    error_message = "DDoS plans require consistent ownership flags and a known resource-group parent for creation; unmanaged references additionally require an explicit name."
  }

  validation {
    condition = alltrue([
      for value in var.ddos_protection_plans : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
