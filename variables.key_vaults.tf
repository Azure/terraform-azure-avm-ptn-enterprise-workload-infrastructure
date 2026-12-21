variable "key_vaults" {
  type = map(object({
    creation_enabled     = optional(bool, true)
    is_existing_resource = optional(bool, false)
    location             = optional(string, "")
    lock_key             = optional(string, "")
    name                 = optional(string, "")
    private_endpoints = optional(map(object({
      preset_key                      = string
      subnet_key                      = string
      application_security_group_keys = optional(set(string), [])
      creation_enabled                = optional(bool, true)
      lock_key                        = optional(string, "")
      name                            = optional(string, "")
      private_dns_zone_group_manage   = optional(bool, true)
      resource_group_key              = optional(string, "")
    })), {})
    public_network_access = optional(string, "Disabled")
    network_security_perimeter = optional(object({
      profile_key = string
      access_mode = optional(string, "Enforced")
    }))
    purge_protection_enabled = optional(bool, true)
    resource_group_key       = optional(string, "")
    role_assignments = optional(map(object({
      role_definition_id_or_name = string
      entities = map(object({
        security_group_object_id = optional(string, "")
        managed_identity_key     = optional(string, "")
      }))
    })), {})
    sku_name                   = optional(string, "standard")
    soft_delete_retention_days = optional(number, 90)
    tags                       = optional(map(string))
    tenant_id                  = optional(string, "")
  }))
  default     = {}
  description = <<DESCRIPTION
Draft Key Vaults with intended RBAC authorization. Common resource fields apply.
tenant_id selects the vault tenant; sku_name defaults to standard.
public_network_access defaults Disabled (Enabled/SecuredByPerimeter are explicit); purge_protection_enabled defaults true; soft_delete_retention_days defaults to 90.
network_security_perimeter selects a root profile_key and access_mode (Enforced default; Learning/Audit are explicit non-enforcing modes). It requires a managed vault, an available profile beneath a managed perimeter, and public_network_access=SecuredByPerimeter.
private_endpoints maps endpoint aliases to preset_key (a key_vaults/vault preset), subnet_key, optional application_security_group_keys, creation_enabled, name, optional resource_group_key (defaults to the vault parent), and private_dns_zone_group_manage.
Nested endpoints combine the owning vault, endpoint, and private_endpoints family creation gates. private_dns_zone_group_manage=false delegates zone-group ownership to policy.
Endpoint lock_key optionally overrides the vault lock descriptor; empty inherits it, and an explicitly disabled descriptor opts out.
role_assignments maps role aliases to role_definition_id_or_name and nested entities. Each entity selects exactly one existing security_group_object_id (GUID) or available managed_identity_key.
The owning AVM module manages assignments; existing vault references cannot request assignments or endpoints. Group existence/tenant membership requires deployment-time verification.
Secret values, certificate material, and key data-plane operations are not part of this draft.
BYOR references never change vault properties or authorization.
- creation_enabled defaults true and combines with enabled_resources.key_vaults for creation.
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
      for value in var.key_vaults : value == null ? false :
      contains(["Disabled", "Enabled", "SecuredByPerimeter"], value.public_network_access) &&
      (value.network_security_perimeter == null ? true : value.network_security_perimeter.profile_key == null ? false :
        !value.is_existing_resource && value.public_network_access == "SecuredByPerimeter" &&
        contains(["Enforced", "Learning", "Audit"], value.network_security_perimeter.access_mode) &&
        lookup(var.network_security_perimeter_profiles, value.network_security_perimeter.profile_key, null) != null &&
        (!value.creation_enabled || !lookup(var.enabled_resources, "key_vaults", false) ||
      contains(local.associable_network_security_perimeter_profile_keys, value.network_security_perimeter.profile_key)))
    ])
    error_message = "Key Vault NSP opt-in requires a managed vault, an available profile beneath a managed perimeter, a supported access mode, and SecuredByPerimeter public access."
  }

  validation {
    condition = alltrue(flatten([
      for value in var.key_vaults : value == null ? [false] : [
        for key, endpoint in value.private_endpoints : endpoint == null ? false : endpoint.preset_key == null || endpoint.subnet_key == null ? false :
        trimspace(key) != "" && !value.is_existing_resource &&
        (endpoint.lock_key == "" || lookup(var.resource_locks, endpoint.lock_key, null) != null) &&
        (lookup(var.private_endpoints, endpoint.preset_key, null) == null ? false :
          var.private_endpoints[endpoint.preset_key].resource_type == "key_vaults" &&
          (!value.creation_enabled || !endpoint.creation_enabled || !lookup(var.enabled_resources, "key_vaults", false) ||
            !lookup(var.enabled_resources, "private_endpoints", false) || !endpoint.private_dns_zone_group_manage ||
        contains(local.available_private_link_dns_zone_keys, var.private_endpoints[endpoint.preset_key].private_link_dns_zone_key))) &&
        (lookup(var.subnets, endpoint.subnet_key, null) == null ? false :
          !value.creation_enabled || !endpoint.creation_enabled || !lookup(var.enabled_resources, "key_vaults", false) ||
          !lookup(var.enabled_resources, "private_endpoints", false) || var.subnets[endpoint.subnet_key].is_existing_resource ||
        (var.subnets[endpoint.subnet_key].creation_enabled && lookup(var.enabled_resources, "subnets", false))) &&
        (endpoint.resource_group_key == "" || lookup(var.resource_groups, endpoint.resource_group_key, null) != null) &&
        alltrue([for asg in endpoint.application_security_group_keys : asg == null ? false :
          lookup(var.application_security_groups, asg, null) == null ? false :
          !value.creation_enabled || !endpoint.creation_enabled || !lookup(var.enabled_resources, "key_vaults", false) ||
          !lookup(var.enabled_resources, "private_endpoints", false) || var.application_security_groups[asg].is_existing_resource ||
        (var.application_security_groups[asg].creation_enabled && lookup(var.enabled_resources, "application_security_groups", false))])
      ]
    ]))
    error_message = "Vault endpoints require a managed vault, a vault preset, an available subnet/ASGs, and a known optional endpoint resource group."
  }
  validation {
    condition = alltrue([
      for value in var.key_vaults : value == null ? false :
      (!value.is_existing_resource || length(value.role_assignments) == 0) &&
      alltrue([for key, role in value.role_assignments : role == null ? false : role.role_definition_id_or_name == null || role.entities == null ? false :
        trimspace(key) != "" && try(trimspace(role.role_definition_id_or_name) != "", false) && length(role.entities) > 0 &&
        (startswith(role.role_definition_id_or_name, "/") ? can(provider::azapi::parse_resource_id("Microsoft.Authorization/roleDefinitions", role.role_definition_id_or_name)) : true) &&
        alltrue([for entity_key, entity in role.entities : entity == null ? false :
          trimspace(entity_key) != "" && ((entity.security_group_object_id != "") != (entity.managed_identity_key != "")) &&
          (entity.security_group_object_id != "" ? can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", entity.security_group_object_id)) :
            lookup(var.managed_identities, entity.managed_identity_key, null) == null ? false :
            !value.creation_enabled || !lookup(var.enabled_resources, "key_vaults", false) || var.managed_identities[entity.managed_identity_key].is_existing_resource ||
        (var.managed_identities[entity.managed_identity_key].creation_enabled && lookup(var.enabled_resources, "managed_identities", false)))])
      ])
    ])
    error_message = "Vault RBAC requires a managed scope, non-empty role/entity maps, and exactly one valid group GUID or available managed identity key per entity."
  }

  validation {
    condition     = alltrue([for key, value in var.key_vaults : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Key Vault entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.key_vaults : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "key_vaults", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Key Vaults selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.key_vaults : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
