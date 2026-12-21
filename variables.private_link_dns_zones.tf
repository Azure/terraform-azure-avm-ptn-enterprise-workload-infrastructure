variable "private_link_dns_zones" {
  type = map(object({
    creation_enabled     = optional(bool, true)
    is_existing_resource = optional(bool, false)
    lock_key             = optional(string, "")
    name                 = optional(string, "")
    resource_group_key   = optional(string, "")
    tags                 = optional(map(string))
    virtual_network_links = optional(map(object({
      registration_enabled = optional(bool, false)
      resolution_policy    = optional(string, "NxDomainRedirect")
      virtual_network_key  = string
    })), {})
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft private DNS zones dedicated to Private Link, separate from ordinary private_dns_zones.
private_endpoints presets select these aliases; name supplies the cloud-appropriate Private Link zone (or uses the family naming template).
creation_enabled defaults true and combines with enabled_resources.private_link_dns_zones. is_existing_resource defaults false; true requires creation_enabled=false, an explicit non-empty name, and a known resource_group_key regardless of family gates.
virtual_network_links selects VNet keys; Private Link zones cannot enable auto-registration. resolution_policy defaults NxDomainRedirect (public fallback on NXDOMAIN); Default disables fallback. Azure supports fallback only for zones associated with Private Link resources. tags replaces root tags when supplied.
Existing references do not import resources or authorize zone/link/record changes. Disabled non-existing entries may omit identity and are unavailable to dependants.
Switching a managed zone to existing/disabled can destroy it; safe ownership changes require a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.private_link_dns_zones : value == null ? false :
      trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled) &&
      (value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" && length(value.virtual_network_links) == 0 :
      !value.creation_enabled || !lookup(var.enabled_resources, "private_link_dns_zones", false) || contains(keys(var.resource_groups), value.resource_group_key)) &&
      alltrue([for link in value.virtual_network_links : link == null ? false : link.virtual_network_key == null ? false :
        !link.registration_enabled && contains(["Default", "NxDomainRedirect"], link.resolution_policy) &&
        (lookup(var.virtual_networks, link.virtual_network_key, null) == null ? false :
          !value.creation_enabled || !lookup(var.enabled_resources, "private_link_dns_zones", false) ||
          var.virtual_networks[link.virtual_network_key].is_existing_resource ||
      (var.virtual_networks[link.virtual_network_key].creation_enabled && lookup(var.enabled_resources, "virtual_networks", false)))])
    ])
    error_message = "Private Link zones require consistent ownership/identity; unmanaged zones cannot request links, and links require available VNets, disabled registration, and Default/NxDomainRedirect resolution."
  }

  validation {
    condition = alltrue([
      for value in var.private_link_dns_zones : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
