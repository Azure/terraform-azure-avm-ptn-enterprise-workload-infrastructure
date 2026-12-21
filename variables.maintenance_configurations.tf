variable "maintenance_configurations" {
  type = map(object({
    creation_enabled     = optional(bool, true)
    is_existing_resource = optional(bool, false)
    location             = optional(string, "")
    maintenance_scope    = optional(string, "InGuestPatch")
    lock_key             = optional(string, "")
    name                 = optional(string, "")
    resource_group_key   = optional(string, "")
    tags                 = optional(map(string))
    window_key           = optional(string, "")
  }))
  default     = {}
  description = <<DESCRIPTION
Draft maintenance configurations. Common resource fields apply; maintenance_scope defaults to InGuestPatch.
window_key optionally selects a reusable maintenance_windows entry containing scheduling settings.
VM/VMSS maintenance_configuration_keys select assignments.
Patch classifications, reboot policy, and dynamic scopes are deferred, so this is not yet a complete patching configuration.
- creation_enabled defaults true and combines with enabled_resources.maintenance_configurations for creation.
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
      for value in var.maintenance_configurations : value == null ? false :
      value.window_key == "" ? true : lookup(var.maintenance_windows, value.window_key, null) == null ? false : (
        value.maintenance_scope == "InGuestPatch" ?
        tonumber(substr(var.maintenance_windows[value.window_key].duration, 0, 2)) * 60 + tonumber(substr(var.maintenance_windows[value.window_key].duration, 3, 2)) >= 90 &&
        tonumber(substr(var.maintenance_windows[value.window_key].duration, 0, 2)) * 60 + tonumber(substr(var.maintenance_windows[value.window_key].duration, 3, 2)) <= 235 :
        value.maintenance_scope == "Host" ?
        tonumber(substr(var.maintenance_windows[value.window_key].duration, 0, 2)) * 60 + tonumber(substr(var.maintenance_windows[value.window_key].duration, 3, 2)) >= 120 :
        value.maintenance_scope == "OSImage" ?
        tonumber(substr(var.maintenance_windows[value.window_key].duration, 0, 2)) * 60 + tonumber(substr(var.maintenance_windows[value.window_key].duration, 3, 2)) >= 300 : true
      )
    ])
    error_message = "window_key must reference a defined window with scope-compatible duration: InGuestPatch 01:30-03:55, Host at least 02:00, OSImage at least 05:00."
  }

  validation {
    condition     = alltrue([for key, value in var.maintenance_configurations : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Maintenance configuration entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.maintenance_configurations : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "maintenance_configurations", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Maintenance configurations selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.maintenance_configurations : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
