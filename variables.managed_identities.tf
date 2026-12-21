variable "managed_identities" {
  type = map(object({
    creation_enabled     = optional(bool, true)
    is_existing_resource = optional(bool, false)
    location             = optional(string, "")
    lock_key             = optional(string, "")
    name                 = optional(string, "")
    resource_group_key   = optional(string, "")
    role_assignments = optional(map(object({
      role_definition_id_or_name = string
      entities = map(object({
        security_group_object_id = optional(string, "")
        managed_identity_key     = optional(string, "")
      }))
    })), {})
    tags = optional(map(string))
  }))
  default     = {}
  description = <<DESCRIPTION
Draft user-assigned managed identities. Compute and gateways select these aliases through their identity-key fields.
This catalog is distinct from the canonical managed_identities attachment interface on an AVM resource module.
role_assignments grants access ON this identity, not permissions held BY it on other services. Configure those assignments on the destination service.
Each role alias supplies role_definition_id_or_name and an entities map; each entity selects exactly one existing security_group_object_id (GUID) or available managed_identity_key. Assignments are owned by the identity's AVM module; existing scope references cannot request them.
- creation_enabled defaults true and combines with enabled_resources.managed_identities for creation.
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
      for value in var.managed_identities : value == null ? false :
      (!value.is_existing_resource || length(value.role_assignments) == 0) &&
      alltrue([for key, role in value.role_assignments : role == null ? false : role.role_definition_id_or_name == null || role.entities == null ? false :
        trimspace(key) != "" && try(trimspace(role.role_definition_id_or_name) != "", false) && length(role.entities) > 0 &&
        (startswith(role.role_definition_id_or_name, "/") ? can(provider::azapi::parse_resource_id("Microsoft.Authorization/roleDefinitions", role.role_definition_id_or_name)) : true) &&
        alltrue([for entity_key, entity in role.entities : entity == null ? false :
          trimspace(entity_key) != "" && ((entity.security_group_object_id != "") != (entity.managed_identity_key != "")) &&
          (entity.security_group_object_id != "" ? can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", entity.security_group_object_id)) :
            lookup(var.managed_identities, entity.managed_identity_key, null) == null ? false :
            !value.creation_enabled || !lookup(var.enabled_resources, "managed_identities", false) || var.managed_identities[entity.managed_identity_key].is_existing_resource ||
        (var.managed_identities[entity.managed_identity_key].creation_enabled && lookup(var.enabled_resources, "managed_identities", false)))])
      ])
    ])
    error_message = "Identity RBAC requires a managed scope, non-empty role/entity maps, and exactly one valid group GUID or available managed identity key per entity."
  }

  validation {
    condition     = alltrue([for key, value in var.managed_identities : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Managed identity entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.managed_identities : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "managed_identities", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Managed identities selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.managed_identities : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
