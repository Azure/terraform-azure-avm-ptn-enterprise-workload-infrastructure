variable "subnets" {
  type = map(object({
    address_prefixes = optional(set(string), [])
    creation_enabled = optional(bool, true)
    delegations = optional(map(object({
      service_name = string
      actions      = optional(set(string), [])
    })), {})
    is_existing_resource              = optional(bool, false)
    lock_key                          = optional(string, "")
    name                              = optional(string, "")
    nat_gateway_key                   = optional(string, "")
    network_security_group_key        = optional(string, "")
    private_endpoint_network_policies = optional(string, "Disabled")
    route_table_key                   = optional(string, "")
    service_endpoints                 = optional(set(string), [])
    virtual_network_key               = optional(string, "")
  }))
  default     = {}
  description = <<DESCRIPTION
Subnets composed through their owning VNet AVM. virtual_network_key selects the actual parent from virtual_networks, not a resource group.
- address_prefixes contains subnet CIDRs; name overrides the family template.
- network_security_group_key, route_table_key, and nat_gateway_key currently select existing association targets from their respective resource maps. Managed targets fail explicitly until their owners are wired.
- service_endpoints contains Azure service names; private_endpoint_network_policies selects Disabled, Enabled, NetworkSecurityGroupEnabled, or RouteTableEnabled.
- delegations maps stable delegation aliases to service_name. The draft actions field must currently remain empty because the pinned VNet AVM cannot forward it; non-empty actions fail explicitly for created subnets.
- Active subnet creation requires an available module-managed VNet. An unmanaged VNet permits existing subnet references and peerings only, never new subnets or property updates.
- creation_enabled defaults true and combines with enabled_resources.subnets for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- virtual_network_key selects the actual parent in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
Existing references may omit creation-only fields, including address_prefixes. When selected by an active NSG rule, their address_prefixes are read from Azure, not taken from this input; addressPrefix and addressPrefixes are normalized into one collection. Unreferenced existing subnets are not read.
Existing references do not import resources or grant property, child-resource, or association ownership.
Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for value in var.subnets : value == null ? true :
      value.is_existing_resource || !value.creation_enabled || !lookup(var.enabled_resources, "subnets", false) ? true :
      !try(var.resource_locks[value.lock_key].enabled, false) ? true :
      !try(var.resource_locks[var.virtual_networks[value.virtual_network_key].lock_key].enabled && var.resource_locks[var.virtual_networks[value.virtual_network_key].lock_key].kind == "ReadOnly", false)
    ])
    error_message = "An explicit subnet lock cannot be combined with its VNet's ReadOnly lock: the pinned owner can lock the VNet before the external child lock is created. Rely on the inherited ReadOnly lock instead."
  }

  validation {
    condition = alltrue([
      for value in var.subnets : value == null ? false :
      value.is_existing_resource ?
      length(value.delegations) == 0 && length(value.service_endpoints) == 0 &&
      value.nat_gateway_key == "" && value.network_security_group_key == "" && value.route_table_key == "" :
      !value.creation_enabled || !lookup(var.enabled_resources, "subnets", false) ? true :
      lookup(var.virtual_networks, value.virtual_network_key, null) == null ? false :
      !var.virtual_networks[value.virtual_network_key].is_existing_resource &&
      var.virtual_networks[value.virtual_network_key].creation_enabled && lookup(var.enabled_resources, "virtual_networks", false)
    ])
    error_message = "New subnets require a managed available VNet; existing subnets cannot request delegation, endpoint, or association changes."
  }

  validation {
    condition = alltrue(flatten([
      for value in var.subnets : value == null ? [false] : [
        for key, delegation in value.delegations : delegation == null ? false :
        trimspace(key) != "" && can(regex("^[A-Za-z][A-Za-z0-9.]*/[A-Za-z][A-Za-z0-9]*$", delegation.service_name)) &&
        alltrue([for action in delegation.actions : action == null ? false : trimspace(action) != ""])
      ]
    ]))
    error_message = "Delegations require non-empty keys, a provider/resource service_name, and non-empty actions when supplied."
  }

  validation {
    condition     = alltrue([for key, value in var.subnets : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Subnet entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.subnets : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.virtual_networks), value.virtual_network_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "subnets", false) ||
        (contains(keys(var.virtual_networks), value.virtual_network_key) && length(value.address_prefixes) > 0 && alltrue([for cidr in value.address_prefixes : can(cidrhost(cidr, 0))]))
      )
    ])
    error_message = "Subnets selected for creation require a known virtual_network_key and non-empty valid address_prefixes; existing references require a known virtual_network_key and explicit non-empty name, regardless of creation gates."
  }
  validation {
    condition     = alltrue([for value in var.subnets : value == null ? false : contains(["Disabled", "Enabled", "NetworkSecurityGroupEnabled", "RouteTableEnabled"], value.private_endpoint_network_policies)])
    error_message = "private_endpoint_network_policies must be a supported subnet policy mode."
  }

  validation {
    condition = alltrue([
      for value in var.subnets : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
