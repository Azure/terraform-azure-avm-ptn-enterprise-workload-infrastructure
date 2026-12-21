variable "route_tables" {
  type = map(object({
    bgp_route_propagation_enabled = optional(bool, true)
    creation_enabled              = optional(bool, true)
    is_existing_resource          = optional(bool, false)
    location                      = optional(string, "")
    lock_key                      = optional(string, "")
    name                          = optional(string, "")
    resource_group_key            = optional(string, "")
    routes                        = optional(set(string), [])
    tags                          = optional(map(string))
  }))
  default     = {}
  description = <<DESCRIPTION
Draft route tables. Common resource fields apply; subnets reference these map keys.
bgp_route_propagation_enabled controls learned routes. routes is a set of keys from the reusable routes catalog.
Route definitions are applied by the owning route table; a reusable definition does not independently create an Azure resource.
No routes or associations are written for BYOR entries.
- creation_enabled defaults true and combines with enabled_resources.route_tables for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent from resource_groups in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
- location falls back to the root location; tags replaces root tags when supplied. These settings apply only to creation.
Existing references do not import resources or grant property, child-resource, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for value in var.route_tables : value == null ? false :
      alltrue([for key in value.routes : key == null ? false : lookup(var.routes, key, null) != null]) &&
      length(value.routes) == length(distinct([for key in value.routes : key == null ? "invalid:null" :
      lookup(var.routes, key, null) == null ? key : var.routes[key].name == "" ? key : var.routes[key].name]))
    ])
    error_message = "Each route-table routes entry must reference a defined route key; effective route names must be unique within the table."
  }

  validation {
    condition     = alltrue([for key, value in var.route_tables : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Route table entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.route_tables : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "route_tables", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Route tables selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.route_tables : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }

  validation {
    condition = alltrue([
      for value in var.route_tables : value == null ? false :
      !value.is_existing_resource || (length(value.routes) == 0)
    ])
    error_message = "Unmanaged route_tables cannot request owned child-resource creation or updates."
  }
}
