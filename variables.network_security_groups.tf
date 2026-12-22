variable "network_security_groups" {
  type = map(object({
    creation_enabled     = optional(bool, true)
    is_existing_resource = optional(bool, false)
    location             = optional(string, "")
    lock_key             = optional(string, "")
    name                 = optional(string, "")
    resource_group_key   = optional(string, "")
    security_rules       = optional(set(string), [])
    tags                 = optional(map(string))
  }))
  default     = {}
  description = <<DESCRIPTION
Draft NSGs. Common creation, reference, naming, location, resource_group_key, and tag semantics apply.
security_rules is an unordered set of network_security_rules keys. Rules carry explicit priorities; lower priorities are evaluated first and must be unique per direction within each NSG.
Existing NSGs are reference-only. Rule attachment is not implemented yet.
Rules selected by active managed NSGs resolve subnet CIDRs now, including read-only AzAPI lookups for referenced existing subnets. Those reads require existing subnet scopes and read permission, even while NSG provisioning remains unwired.
- creation_enabled defaults true and combines with enabled_resources.network_security_groups for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent from resource_groups in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
- location falls back to the root location; tags replaces root tags when supplied. These settings apply only to creation.
Existing references do not import resources or grant property, child-resource, NIC, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition     = alltrue([for key, value in var.network_security_groups : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "NSG entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.network_security_groups : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "network_security_groups", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "NSGs selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }
  validation {
    condition = alltrue([
      for group in var.network_security_groups : group == null ? false : (
        alltrue([for rule in group.security_rules : rule == null ? false : lookup(var.network_security_rules, rule, null) != null]) &&
        length(group.security_rules) == length(distinct([
          for rule in group.security_rules : rule == null ? "invalid:null" : lookup(var.network_security_rules, rule, null) == null ? rule :
          "${var.network_security_rules[rule].allow.in != null || var.network_security_rules[rule].deny.in != null ? "in" : "out"}:${var.network_security_rules[rule].priority}"
        ]))
      )
    ])
    error_message = "Each NSG's security_rules set must reference defined rules with unique priorities per direction."
  }

  validation {
    condition = alltrue([
      for value in var.network_security_groups : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }

  validation {
    condition = alltrue([
      for value in var.network_security_groups : value == null ? false :
      !value.is_existing_resource || (length(value.security_rules) == 0)
    ])
    error_message = "Unmanaged network_security_groups cannot request owned child-resource creation or updates."
  }
}
