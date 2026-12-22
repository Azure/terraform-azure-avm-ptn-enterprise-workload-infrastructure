variable "virtual_networks" {
  type = map(object({
    address_space                    = optional(set(string), [])
    creation_enabled                 = optional(bool, true)
    ddos_protection_plan_key         = optional(string, "")
    ddos_protection_plan_resource_id = optional(string, "")
    dns_servers                      = optional(set(string), [])
    is_existing_resource             = optional(bool, false)
    ipam_pool_prefix_allocations = optional(map(object({
      pool_resource_id       = string
      number_of_ip_addresses = number
    })), {})
    location           = optional(string, "")
    lock_key           = optional(string, "")
    name               = optional(string, "")
    resource_group_key = optional(string, "")
    tags               = optional(map(string))
  }))
  default     = {}
  description = <<DESCRIPTION
Virtual networks composed through Azure/avm-res-network-virtualnetwork/azurerm 0.23.0, keyed by stable aliases. Subnets select these aliases through virtual_network_key.
- resource_group_key selects the parent from resource_groups; location falls back to the root location.
- Select either explicit address_space CIDRs or ipam_pool_prefix_allocations, not both. dns_servers contains custom resolver IP addresses.
- IPAM allocations select existing Microsoft.Network/networkManagers/ipamPools by pool_resource_id and a positive integer number_of_ip_addresses. The adapter serializes that number as a string; Azure allocates the CIDRs. No Network Manager or pool is created.
- ddos_protection_plan_key currently selects an existing ddos_protection_plans entry; ddos_protection_plan_resource_id is an alternative direct reference. They are mutually exclusive. Managed DDoS plan attachment fails explicitly until its owner is wired.
- name overrides naming_conventions; tags replaces root tags when supplied.
- creation_enabled defaults true and combines with enabled_resources.virtual_networks for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
Existing references may omit address_space, dns_servers, location, and tags; these apply only to creation.
Existing references do not import resources or grant property, child-resource, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for value in var.virtual_networks : value == null ? true :
      !value.is_existing_resource && (!value.creation_enabled || !lookup(var.enabled_resources, "virtual_networks", false)) ? true :
      lookup(var.resource_groups, value.resource_group_key, null) == null ? true :
      var.resource_groups[value.resource_group_key].is_existing_resource ||
      (var.resource_groups[value.resource_group_key].creation_enabled && lookup(var.enabled_resources, "resource_groups", false))
    ])
    error_message = "Active virtual networks require an available managed or existing resource-group parent, not a disabled resource group."
  }

  validation {
    condition = alltrue([
      for value in var.virtual_networks : value == null ? false :
      value.ddos_protection_plan_resource_id == "" || can(provider::azapi::parse_resource_id("Microsoft.Network/ddosProtectionPlans", value.ddos_protection_plan_resource_id))
    ])
    error_message = "ddos_protection_plan_resource_id must be empty or a valid DDoS protection plan resource ID."
  }

  validation {
    condition     = alltrue([for key, value in var.virtual_networks : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Virtual network entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.virtual_networks : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "virtual_networks", false) ||
        (contains(keys(var.resource_groups), value.resource_group_key) && ((length(value.address_space) > 0) != (length(value.ipam_pool_prefix_allocations) > 0)) && alltrue([for cidr in value.address_space : can(cidrhost(cidr, 0))]))
      )
    ])
    error_message = "Virtual networks selected for creation require a known resource_group_key and either valid address_space or IPAM allocations; existing references require a known resource_group_key and explicit name."
  }

  validation {
    condition = alltrue(flatten([
      for value in var.virtual_networks : value == null ? [false] : [
        for key, allocation in value.ipam_pool_prefix_allocations : allocation == null ? false : allocation.number_of_ip_addresses == null ? false :
        trimspace(key) != "" && can(provider::azapi::parse_resource_id("Microsoft.Network/networkManagers/ipamPools", allocation.pool_resource_id)) &&
        allocation.number_of_ip_addresses > 0 && floor(allocation.number_of_ip_addresses) == allocation.number_of_ip_addresses
      ]
    ]))
    error_message = "IPAM allocations require non-empty keys, valid IPAM pool resource IDs, and positive integer address counts."
  }
  validation {
    condition = alltrue([
      for value in var.virtual_networks : value == null ? false :
      value.ddos_protection_plan_key == "" ? true :
      value.ddos_protection_plan_resource_id == "" && lookup(var.ddos_protection_plans, value.ddos_protection_plan_key, null) != null &&
      (value.is_existing_resource || !value.creation_enabled || !lookup(var.enabled_resources, "virtual_networks", false) ||
      contains(local.available_ddos_protection_plan_keys, value.ddos_protection_plan_key))
    ])
    error_message = "Select either an available DDoS plan key or a direct plan resource ID, not both."
  }

  validation {
    condition = alltrue([
      for value in var.virtual_networks : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
