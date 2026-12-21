variable "virtual_machines" {
  type = map(object({
    deployment_script_keys         = optional(set(string), [])
    capacity_reservation_group_key = optional(string, "")
    creation_enabled               = optional(bool, true)
    data_disk_set_keys             = optional(set(string), [])
    extension_keys                 = optional(set(string), [])
    logical_volume_keys            = optional(set(string), [])
    is_existing_resource           = optional(bool, false)
    location                       = optional(string, "")
    maintenance_configuration_keys = optional(set(string), [])
    managed_identity_keys          = optional(set(string), [])
    lock_key                       = optional(string, "")
    name                           = optional(string, "")
    resource_group_key             = optional(string, "")
    role_assignments = optional(map(object({
      role_definition_id_or_name = string
      entities = map(object({
        security_group_object_id = optional(string, "")
        managed_identity_key     = optional(string, "")
      }))
    })), {})
    specification_key             = optional(string, "")
    tags                          = optional(map(string))
    virtual_machine_scale_set_key = optional(string, "")
    vm_size                       = optional(string, "")
    zone                          = optional(string, "")
  }))
  default     = {}
  description = <<DESCRIPTION
Draft individual VMs. Common resource fields apply; specification_key selects virtual_machine_specifications.
vm_size optionally overrides the specification. zone selects a single availability zone.
managed_identity_keys, maintenance_configuration_keys, and capacity_reservation_group_key select their resource catalogs.
virtual_machine_scale_set_key optionally places the VM in a compatible flexible-orchestration VMSS.
Map keys, not VM names, are relational identity. Existing VMs are reference-only and do not enroll NICs or associations.
role_assignments grants access on the VM through its owning AVM module. Each role alias supplies role_definition_id_or_name and nested entities; each entity selects exactly one existing security_group_object_id (GUID) or available managed_identity_key. Existing VM references cannot request assignments.
- creation_enabled defaults true and combines with enabled_resources.virtual_machines for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent from resource_groups in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
- location falls back to the root location; tags replaces root tags when supplied. These settings apply only to creation.
Existing references do not import resources or grant property, child-resource, NIC, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
data_disk_set_keys selects per-instance data_disk_sets. logical_volume_keys selects OS-specific logical_volumes (and their disk sets); do not select a set both directly and through a volume or reuse LUNs/guest targets.
extension_keys selects a native Windows AD-join profile. deployment_script_keys selects deployment_scripts for explicitly orchestrated guest work, including Linux AD joining; Custom Script Extension is not used.
The selected profiles must match the specification OS; at most one AD-join writer may be selected across both mechanisms. Credentials remain Key Vault references.
Disk sets are templates, not shared writable volumes. Guest disk initialization defaults off and must never format existing disks.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for value in var.virtual_machines : value == null ? false :
      (!value.is_existing_resource || length(value.deployment_script_keys) == 0) &&
      length(value.extension_keys) + length([for script in value.deployment_script_keys : script if try(var.deployment_scripts[script].active_directory_key != "", false)]) <= 1 &&
      alltrue([for script in value.deployment_script_keys : script == null ? false :
        lookup(var.deployment_scripts, script, null) == null ? false :
        lookup(var.virtual_machine_specifications, value.specification_key, null) == null ? false :
        var.deployment_scripts[script].os_type == var.virtual_machine_specifications[value.specification_key].os_type &&
        (!value.creation_enabled || !lookup(var.enabled_resources, "virtual_machines", false) ||
          !lookup(var.enabled_resources, "deployment_scripts", false) || !var.deployment_scripts[script].creation_enabled ||
        contains(local.available_deployment_script_keys, script))
      ])
    ])
    error_message = "Deployment scripts require a managed VM, matching specification OS, available identity/secrets when active, and no competing AD-join writer."
  }

  validation {
    condition = alltrue([
      for value in var.virtual_machines : value == null ? false :
      value.virtual_machine_scale_set_key == "" ? true :
      value.is_existing_resource ? false :
      lookup(var.virtual_machine_scale_sets, value.virtual_machine_scale_set_key, null) == null ? false :
      var.virtual_machine_scale_sets[value.virtual_machine_scale_set_key].orchestration_mode == "Flexible" &&
      (!value.creation_enabled || !lookup(var.enabled_resources, "virtual_machines", false) ||
      (var.virtual_machine_scale_sets[value.virtual_machine_scale_set_key].creation_enabled && lookup(var.enabled_resources, "virtual_machine_scale_sets", false)))
    ])
    error_message = "VMSS enrollment requires a managed VM and an available module-managed Flexible VMSS."
  }

  validation {
    condition = alltrue([
      for value in var.virtual_machines : value == null ? false :
      (!value.is_existing_resource || length(value.role_assignments) == 0) &&
      alltrue([for key, role in value.role_assignments : role == null ? false : role.role_definition_id_or_name == null || role.entities == null ? false :
        trimspace(key) != "" && try(trimspace(role.role_definition_id_or_name) != "", false) && length(role.entities) > 0 &&
        (startswith(role.role_definition_id_or_name, "/") ? can(provider::azapi::parse_resource_id("Microsoft.Authorization/roleDefinitions", role.role_definition_id_or_name)) : true) &&
        alltrue([for entity_key, entity in role.entities : entity == null ? false :
          trimspace(entity_key) != "" && ((entity.security_group_object_id != "") != (entity.managed_identity_key != "")) &&
          (entity.security_group_object_id != "" ? can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", entity.security_group_object_id)) :
            lookup(var.managed_identities, entity.managed_identity_key, null) == null ? false :
            !value.creation_enabled || !lookup(var.enabled_resources, "virtual_machines", false) || var.managed_identities[entity.managed_identity_key].is_existing_resource ||
        (var.managed_identities[entity.managed_identity_key].creation_enabled && lookup(var.enabled_resources, "managed_identities", false)))])
      ])
    ])
    error_message = "VM RBAC requires a managed scope, non-empty role/entity maps, and exactly one valid group GUID or available managed identity key per entity."
  }

  validation {
    condition     = alltrue([for key, value in var.virtual_machines : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "VM entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.virtual_machines : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "virtual_machines", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "VMs selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.virtual_machines : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }

  validation {
    condition = alltrue([
      for value in var.virtual_machines : value == null ? false :
      (!value.is_existing_resource || (
        length(value.extension_keys) == 0 && length(value.data_disk_set_keys) == 0 && length(value.logical_volume_keys) == 0 &&
        length(value.managed_identity_keys) == 0 && length(value.maintenance_configuration_keys) == 0 &&
        value.specification_key == "" && value.capacity_reservation_group_key == ""
      )) &&
      length(value.extension_keys) <= 1 &&
      alltrue([for disk_set in value.data_disk_set_keys : disk_set == null ? false : lookup(var.data_disk_sets, disk_set, null) != null]) &&
      alltrue([for extension in value.extension_keys : extension == null ? false :
        lookup(var.virtual_machine_extensions, extension, null) == null ? false :
        lookup(var.virtual_machine_specifications, value.specification_key, null) == null ? false :
        var.virtual_machine_extensions[extension].os_type == var.virtual_machine_specifications[value.specification_key].os_type &&
        (!value.creation_enabled || !lookup(var.enabled_resources, "virtual_machines", false) || contains(local.available_virtual_machine_extension_keys, extension))
      ]) &&
      alltrue([for volume in value.logical_volume_keys : volume == null ? false :
        lookup(var.logical_volumes, volume, null) == null ? false :
        lookup(var.virtual_machine_specifications, value.specification_key, null) == null ? false :
        var.virtual_machine_specifications[value.specification_key].os_type == (var.logical_volumes[volume].linux != null ? "Linux" : "Windows")
      ])
    ])
    error_message = "Compute disk/volume/extension keys must exist and match the specification OS; domain joining permits one available profile, and unmanaged VMs cannot request guest/NIC/disk/identity/maintenance changes."
  }
  validation {
    condition = alltrue([
      for value in var.virtual_machines : value == null ? false :
      length(flatten(concat(
        [for disk_set in value.data_disk_set_keys : try(local.data_disk_set_luns[disk_set], [])],
        [for volume in value.logical_volume_keys : try(local.logical_volume_luns[volume], [])]
        ))) == length(distinct(flatten(concat(
          [for disk_set in value.data_disk_set_keys : try(local.data_disk_set_luns[disk_set], [])],
          [for volume in value.logical_volume_keys : try(local.logical_volume_luns[volume], [])]
      )))) &&
      length(value.logical_volume_keys) == length(distinct([for volume in value.logical_volume_keys : try(local.logical_volume_targets[volume], volume)])) &&
      length(value.logical_volume_keys) == length(distinct([for volume in value.logical_volume_keys : try(local.logical_volume_guest_names[volume], volume)]))
    ])
    error_message = "A compute instance cannot reuse a LUN, disk set, volume target, or guest volume-group/pool name across selected disk/volume profiles."
  }
}
