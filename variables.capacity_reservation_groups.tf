variable "capacity_reservation_groups" {
  type = map(object({
    creation_enabled     = optional(bool, true)
    is_existing_resource = optional(bool, false)
    location             = optional(string, "")
    lock_key             = optional(string, "")
    name                 = optional(string, "")
    reservations = optional(map(object({
      capacity = number
      vm_size  = string
      zone     = optional(string, "")
    })), {})
    resource_group_key = optional(string, "")
    tags               = optional(map(string))
    zones              = optional(set(string), [])
  }))
  default     = {}
  description = <<DESCRIPTION
Draft on-demand capacity reservation groups. Common resource fields apply; zones selects group availability zones.
reservations is keyed by reservation name, with capacity, vm_size, and optional zone.
VMs/VMSS select the group through capacity_reservation_group_key.
This draft treats child reservations as group-owned; BYOR groups do not authorize creation or mutation of their reservations.
- creation_enabled defaults true and combines with enabled_resources.capacity_reservation_groups for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent from resource_groups in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
- location falls back to the root location; tags replaces root tags when supplied. These settings apply only to creation.
Existing references do not import resources or grant property, child-resource, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition     = alltrue([for key, value in var.capacity_reservation_groups : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Capacity reservation group entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.capacity_reservation_groups : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "capacity_reservation_groups", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Capacity reservation groups selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.capacity_reservation_groups : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }

  validation {
    condition = alltrue([
      for value in var.capacity_reservation_groups : value == null ? false :
      !value.is_existing_resource || (length(value.reservations) == 0)
    ])
    error_message = "Unmanaged capacity_reservation_groups cannot request owned child-resource creation or updates."
  }
}
