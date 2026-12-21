variable "private_dns_zones" {
  type = map(object({
    creation_enabled     = optional(bool, true)
    is_existing_resource = optional(bool, false)
    lock_key             = optional(string, "")
    name                 = optional(string, "")
    resource_group_key   = optional(string, "")
    tags                 = optional(map(string))
    virtual_network_links = optional(map(object({
      registration_enabled = optional(bool, false)
      resolution_policy    = optional(string, "Default")
      virtual_network_key  = string
    })), {})
  }))
  default     = {}
  description = <<DESCRIPTION
Draft ordinary private DNS zones, separate from private_link_dns_zones. Common resource fields apply except location (zones are global).
name is the DNS zone name; the default naming template uses the map key unchanged.
virtual_network_links is keyed by link name with virtual_network_key, registration_enabled, and resolution_policy (Default only).
NxDomainRedirect is supported only for Private Link-associated zones; configure those through private_link_dns_zones.
Private Link presets select private_link_dns_zones instead of this catalog.
BYOR zones are reference-only; links and records on existing zones are prohibited.
- creation_enabled defaults true and combines with enabled_resources.private_dns_zones for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent from resource_groups in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
- tags replaces root tags when supplied and applies only to creation.
Existing references do not import resources or grant property, child-resource, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for value in var.private_dns_zones : value == null ? false :
      (!value.is_existing_resource || length(value.virtual_network_links) == 0) &&
      alltrue([for key, link in value.virtual_network_links : link == null ? false : link.virtual_network_key == null ? false :
        trimspace(key) != "" && link.resolution_policy == "Default" &&
        (lookup(var.virtual_networks, link.virtual_network_key, null) == null ? false :
          !value.creation_enabled || !lookup(var.enabled_resources, "private_dns_zones", false) ||
          var.virtual_networks[link.virtual_network_key].is_existing_resource ||
        (var.virtual_networks[link.virtual_network_key].creation_enabled && lookup(var.enabled_resources, "virtual_networks", false)))
      ])
    ])
    error_message = "Ordinary private-zone links require available VNet keys and Default resolution; unmanaged zones cannot request links."
  }

  validation {
    condition     = alltrue([for key, value in var.private_dns_zones : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Private DNS zone entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.private_dns_zones : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "private_dns_zones", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Private DNS zones selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.private_dns_zones : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
