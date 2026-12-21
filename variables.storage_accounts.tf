variable "storage_accounts" {
  type = map(object({
    account_kind                   = optional(string, "StorageV2")
    account_replication_type       = optional(string, "ZRS")
    account_tier                   = optional(string, "Standard")
    creation_enabled               = optional(bool, true)
    azure_files_authentication_key = optional(string, "")
    file_share_billing_model       = optional(string, "paygo")
    is_existing_resource           = optional(bool, false)
    location                       = optional(string, "")
    lock_key                       = optional(string, "")
    name                           = optional(string, "")
    network_security_perimeter = optional(object({
      profile_key = string
      access_mode = optional(string, "Enforced")
    }))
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
    resource_group_key    = optional(string, "")
    role_assignments = optional(map(object({
      role_definition_id_or_name = string
      entities = map(object({
        security_group_object_id = optional(string, "")
        managed_identity_key     = optional(string, "")
      }))
    })), {})
    shared_access_key_enabled = optional(bool, false)
    tags                      = optional(map(string))
  }))
  default     = {}
  description = <<DESCRIPTION
Draft storage accounts. Common resource fields apply.
account_kind, account_tier, and account_replication_type default to StorageV2, Standard, and ZRS. Explicit names for new accounts must be 3-24 lowercase letters/digits.
public_network_access defaults Disabled and accepts Enabled, Disabled, or SecuredByPerimeter; shared_access_key_enabled defaults false.
network_security_perimeter optionally selects a root profile_key and access_mode (Enforced default, Learning/Audit explicit). Opt-in requires a managed account, a managed available perimeter/profile association scope, and public_network_access=SecuredByPerimeter. Learning/Audit are not enforcement.
storage_containers, storage_tables, storage_queues, and storage_file_shares select account keys to fan out child creation through the account-owning AVM module.
file_share_billing_model accepts paygo (Standard StorageV2), provisioned_v1 (Premium FileStorage), or provisioned_v2 (Standard/Premium FileStorage, using the corresponding V2 SKU name). Availability varies by region.
azure_files_authentication_key selects azure_files_authentication; it configures SMB identity settings, not the external AD domain-join workflow.
private_endpoints maps endpoint aliases to preset_key, subnet_key, optional application_security_group_keys, creation_enabled, name, optional resource_group_key (defaults to the account's parent), and private_dns_zone_group_manage.
Presets must target storage_accounts and a service supported by this account kind. Endpoints are created only when the account, endpoint, and family gates permit creation.
private_dns_zone_group_manage=false delegates DNS integration to policy; the preset still identifies the intended zone but this module must not write its zone group.
Endpoint lock_key optionally overrides the account lock descriptor; empty inherits it, and an explicitly disabled descriptor opts out.
role_assignments maps arbitrary role aliases to role_definition_id_or_name and an entities map. Each entity selects exactly one existing security_group_object_id (GUID) or available managed_identity_key; groups are not created or discovered by this draft.
Role assignments remain owned by the account's AVM interface. Existing account references cannot request child resources, endpoint creation, or role assignments.
BYOR references never change account properties or create service children.
- creation_enabled defaults true and combines with enabled_resources.storage_accounts for creation.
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
      for value in var.storage_accounts : value == null ? false :
      lookup(var.azure_files_authentication, value.azure_files_authentication_key, null) == null ? true :
      var.azure_files_authentication[value.azure_files_authentication_key].directory_type != "AD" ? true :
      length([
        for other in var.storage_accounts : other if other == null ? false :
        lookup(var.azure_files_authentication, other.azure_files_authentication_key, null) == null ? false :
        var.azure_files_authentication[other.azure_files_authentication_key].directory_type == "AD" &&
        var.azure_files_authentication[other.azure_files_authentication_key].storage_sid == var.azure_files_authentication[value.azure_files_authentication_key].storage_sid
      ]) == 1
    ])
    error_message = "Each AD Files storage SID is account-specific and cannot be consumed by multiple accounts, even through different profile aliases."
  }

  validation {
    condition = alltrue([
      for value in var.storage_accounts : value == null ? false :
      contains(["Disabled", "Enabled", "SecuredByPerimeter"], value.public_network_access) &&
      (value.network_security_perimeter == null ? true : value.network_security_perimeter.profile_key == null ? false :
        !value.is_existing_resource && value.public_network_access == "SecuredByPerimeter" &&
        contains(["Enforced", "Learning", "Audit"], value.network_security_perimeter.access_mode) &&
        lookup(var.network_security_perimeter_profiles, value.network_security_perimeter.profile_key, null) != null &&
        (!value.creation_enabled || !lookup(var.enabled_resources, "storage_accounts", false) ||
      contains(local.associable_network_security_perimeter_profile_keys, value.network_security_perimeter.profile_key)))
    ])
    error_message = "Storage NSP opt-in requires a managed account, an available profile beneath a managed perimeter, a supported access mode, and SecuredByPerimeter public access."
  }

  validation {
    condition = alltrue([
      for value in var.storage_accounts : value == null ? false : value.is_existing_resource ? true : (
        (value.name == "" || can(regex("^[a-z0-9]{3,24}$", value.name))) &&
        contains(["StorageV2", "BlobStorage", "BlockBlobStorage", "FileStorage"], value.account_kind) &&
        contains(["Standard", "Premium"], value.account_tier) &&
        contains(["LRS", "ZRS", "GRS", "RAGRS", "GZRS", "RAGZRS"], value.account_replication_type) &&
        (value.account_kind == "FileStorage" ?
          (value.file_share_billing_model == "provisioned_v2" ?
            contains(value.account_tier == "Premium" ? ["LRS", "ZRS"] : ["LRS", "ZRS", "GRS", "GZRS"], value.account_replication_type) :
          value.file_share_billing_model == "provisioned_v1" && value.account_tier == "Premium" && contains(["LRS", "ZRS"], value.account_replication_type)) :
          value.file_share_billing_model == "paygo" &&
          (value.account_kind == "BlockBlobStorage" ? value.account_tier == "Premium" && contains(["LRS", "ZRS"], value.account_replication_type) :
        value.account_tier == "Standard"))
      )
    ])
    error_message = "Storage account kind/tier/replication and Files billing model must form a supported combination; provisioned Files requires FileStorage and Premium replication is LRS/ZRS."
  }
  validation {
    condition = alltrue([
      for value in var.storage_accounts : value == null ? false :
      value.azure_files_authentication_key == "" ? true :
      !value.is_existing_resource &&
      contains(["StorageV2", "FileStorage"], value.account_kind) &&
      lookup(var.azure_files_authentication, value.azure_files_authentication_key, null) != null
    ])
    error_message = "Azure Files authentication requires a managed StorageV2/FileStorage account and a defined authentication profile."
  }
  validation {
    condition = alltrue(flatten([
      for value in var.storage_accounts : value == null ? [false] : [
        for key, endpoint in value.private_endpoints : endpoint == null ? false : endpoint.preset_key == null || endpoint.subnet_key == null ? false :
        trimspace(key) != "" && !value.is_existing_resource &&
        (endpoint.lock_key == "" || lookup(var.resource_locks, endpoint.lock_key, null) != null) &&
        (lookup(var.private_endpoints, endpoint.preset_key, null) == null ? false :
          var.private_endpoints[endpoint.preset_key].resource_type == "storage_accounts" &&
          (!value.creation_enabled || !endpoint.creation_enabled || !lookup(var.enabled_resources, "storage_accounts", false) ||
            !lookup(var.enabled_resources, "private_endpoints", false) || !endpoint.private_dns_zone_group_manage ||
          contains(local.available_private_link_dns_zone_keys, var.private_endpoints[endpoint.preset_key].private_link_dns_zone_key)) &&
          (value.account_kind == "FileStorage" ? var.private_endpoints[endpoint.preset_key].subresource_name == "file" :
        contains(["BlobStorage", "BlockBlobStorage"], value.account_kind) ? contains(["blob", "blob_secondary"], var.private_endpoints[endpoint.preset_key].subresource_name) : true)) &&
        (lookup(var.subnets, endpoint.subnet_key, null) == null ? false :
          !value.creation_enabled || !endpoint.creation_enabled || !lookup(var.enabled_resources, "storage_accounts", false) ||
          !lookup(var.enabled_resources, "private_endpoints", false) || var.subnets[endpoint.subnet_key].is_existing_resource ||
        (var.subnets[endpoint.subnet_key].creation_enabled && lookup(var.enabled_resources, "subnets", false))) &&
        (endpoint.resource_group_key == "" || lookup(var.resource_groups, endpoint.resource_group_key, null) != null) &&
        alltrue([for asg in endpoint.application_security_group_keys : asg == null ? false :
          lookup(var.application_security_groups, asg, null) == null ? false :
          !value.creation_enabled || !endpoint.creation_enabled || !lookup(var.enabled_resources, "storage_accounts", false) ||
          !lookup(var.enabled_resources, "private_endpoints", false) || var.application_security_groups[asg].is_existing_resource ||
        (var.application_security_groups[asg].creation_enabled && lookup(var.enabled_resources, "application_security_groups", false))])
      ]
    ]))
    error_message = "Storage endpoints require a managed account, a compatible storage preset, an available subnet/ASGs, and a known optional endpoint resource group."
  }
  validation {
    condition = alltrue([
      for value in var.storage_accounts : value == null ? false :
      (!value.is_existing_resource || length(value.role_assignments) == 0) &&
      alltrue([for key, role in value.role_assignments : role == null ? false : role.role_definition_id_or_name == null || role.entities == null ? false :
        trimspace(key) != "" && try(trimspace(role.role_definition_id_or_name) != "", false) && length(role.entities) > 0 &&
        (startswith(role.role_definition_id_or_name, "/") ? can(provider::azapi::parse_resource_id("Microsoft.Authorization/roleDefinitions", role.role_definition_id_or_name)) : true) &&
        alltrue([for entity_key, entity in role.entities : entity == null ? false :
          trimspace(entity_key) != "" && ((entity.security_group_object_id != "") != (entity.managed_identity_key != "")) &&
          (entity.security_group_object_id != "" ? can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", entity.security_group_object_id)) :
            lookup(var.managed_identities, entity.managed_identity_key, null) == null ? false :
            !value.creation_enabled || !lookup(var.enabled_resources, "storage_accounts", false) || var.managed_identities[entity.managed_identity_key].is_existing_resource ||
        (var.managed_identities[entity.managed_identity_key].creation_enabled && lookup(var.enabled_resources, "managed_identities", false)))])
      ])
    ])
    error_message = "Storage RBAC requires a managed scope, non-empty role/entity maps, and exactly one valid group GUID or available managed identity key per entity."
  }

  validation {
    condition     = alltrue([for key, value in var.storage_accounts : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Storage account entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.storage_accounts : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "storage_accounts", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Storage accounts selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.storage_accounts : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
