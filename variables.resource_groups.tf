variable "resource_groups" {
  type = map(object({
    creation_enabled     = optional(bool, true)
    is_existing_resource = optional(bool, false)
    location             = optional(string, "")
    lock_key             = optional(string, "")
    name                 = optional(string, "")
    subscription_key     = optional(string, "")
    tags                 = optional(map(string))
  }))
  default     = {}
  description = <<DESCRIPTION
Resource groups, keyed by stable aliases, provisioned through a temporary local AzAPI submodule with explicit subscription parent_id until the resource-group AVM supports this scope interface.
- is_existing_resource identifies a reference to a resource group not managed by this module; defaults to false.
- creation_enabled controls per-entry creation eligibility; defaults to true. The resource_groups family gate must also permit creation.
- is_existing_resource=false and creation_enabled=true selects creation when the family gate permits it.
- is_existing_resource=false and creation_enabled=false disables the entry; it is unavailable to dependants.
- is_existing_resource=true requires creation_enabled=false and remains reference-only regardless of the family gate.
- is_existing_resource=true and creation_enabled=true is invalid.
- subscription_key selects a GUID from subscriptions for both creation and existing references; the proposed parent is /subscriptions/<GUID>.
- name is required explicitly for an existing reference; for creation it overrides the family naming template.
- Existing references use subscription_key and name as their identity. Referencing does not import the resource or grant management of its properties or children.
- location falls back to the root location and applies only to creation.
- tags overrides the root tags when supplied; an empty map means no tags.
Existing references require a valid subscription_key and a non-empty name even when the family gate is disabled.
Disabled non-existing entries may omit subscription_key and name. Existing references may omit creation-only fields.
Switching a previously managed entry to disabled or existing can plan its destruction. These flags do not pause management or safely relinquish ownership; a separate state-preserving transition is required.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition     = alltrue([for key, value in var.resource_groups : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Resource group entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.resource_groups : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.subscriptions), value.subscription_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "resource_groups", false) || contains(keys(var.subscriptions), value.subscription_key)
      )
    ])
    error_message = "Each resource group selected for creation must select a subscription_key in subscriptions; existing references must also supply a non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.resource_groups : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
