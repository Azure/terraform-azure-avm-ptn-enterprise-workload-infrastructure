variable "network_security_perimeters" {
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
  description = <<DESCRIPTION
Draft Network Security Perimeters. Common resource fields apply.
Profiles live in network_security_perimeter_profiles and select reusable network_security_perimeter_access_rules.
Storage accounts and Key Vaults opt in through their network_security_perimeter object; the perimeter owner must create those associations.
Service eligibility, regional support, identity prerequisites, and control/data-plane sequencing require deployment-time verification.
An existing perimeter does not authorize creation or mutation of its profiles, rules, or associations.
- creation_enabled defaults true and combines with enabled_resources.network_security_perimeters for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent from resource_groups in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
- location falls back to the root location; tags replaces root tags when supplied. These settings apply only to creation.
Existing references do not import resources or grant property, child-resource, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition     = alltrue([for key, value in var.network_security_perimeters : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Network Security Perimeter entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.network_security_perimeters : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "network_security_perimeters", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Network Security Perimeters selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.network_security_perimeters : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
