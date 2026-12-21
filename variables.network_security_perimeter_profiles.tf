variable "network_security_perimeter_profiles" {
  type = map(object({
    access_rule_keys               = optional(set(string), [])
    creation_enabled               = optional(bool, true)
    is_existing_resource           = optional(bool, false)
    lock_key                       = optional(string, "")
    name                           = optional(string, "")
    network_security_perimeter_key = optional(string, "")
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft root-level NSP profiles. network_security_perimeter_key selects the actual parent; access_rule_keys selects reusable network_security_perimeter_access_rules.
creation_enabled combines with enabled_resources.network_security_perimeter_profiles; active creation requires an available module-managed perimeter.
is_existing_resource=true requires creation_enabled=false, an explicit name, a known parent, and no access_rule_keys. Referencing an unmanaged profile does not authorize rule mutation.
Managed profile names default to the map key. Storage accounts and Key Vaults opt in through network_security_perimeter.profile_key and access_mode.
An association may reference an existing profile only when its perimeter is managed here, because the association is a child of that perimeter.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.network_security_perimeter_profiles : value == null ? false :
      can(regex("^[A-Za-z0-9]([A-Za-z0-9_.-]*[A-Za-z0-9_])?$", value.name == "" ? key : value.name)) && length(value.name == "" ? key : value.name) <= 80 &&
      !(value.is_existing_resource && value.creation_enabled) &&
      alltrue([for rule in value.access_rule_keys : rule == null ? false : lookup(var.network_security_perimeter_access_rules, rule, null) != null]) &&
      (value.is_existing_resource ?
        trimspace(value.name) != "" && lookup(var.network_security_perimeters, value.network_security_perimeter_key, null) != null && length(value.access_rule_keys) == 0 :
        !value.creation_enabled || !lookup(var.enabled_resources, "network_security_perimeter_profiles", false) ? true :
        lookup(var.network_security_perimeters, value.network_security_perimeter_key, null) == null ? false :
        !var.network_security_perimeters[value.network_security_perimeter_key].is_existing_resource &&
        var.network_security_perimeters[value.network_security_perimeter_key].creation_enabled &&
      lookup(var.enabled_resources, "network_security_perimeters", false))
    ])
    error_message = "NSP profiles require valid identity/rule keys; active creation needs a managed available perimeter, and existing profiles cannot request rules."
  }

  validation {
    condition = alltrue([
      for value in var.network_security_perimeter_profiles : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
