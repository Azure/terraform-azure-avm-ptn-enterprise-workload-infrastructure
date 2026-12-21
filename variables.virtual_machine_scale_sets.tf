variable "virtual_machine_scale_sets" {
  type = map(object({
    deployment_script_keys         = optional(set(string), [])
    capacity_reservation_group_key = optional(string, "")
    creation_enabled               = optional(bool, true)
    data_disk_set_keys             = optional(set(string), [])
    extension_keys                 = optional(set(string), [])
    logical_volume_keys            = optional(set(string), [])
    instances                      = optional(number, 0)
    is_existing_resource           = optional(bool, false)
    location                       = optional(string, "")
    maintenance_configuration_keys = optional(set(string), [])
    managed_identity_keys          = optional(set(string), [])
    lock_key                       = optional(string, "")
    name                           = optional(string, "")
    orchestration_mode             = optional(string, "Flexible")
    resource_group_key             = optional(string, "")
    specification_key              = optional(string, "")
    tags                           = optional(map(string))
    zones                          = optional(set(string), [])
  }))
  default     = {}
  description = <<DESCRIPTION
Draft module-managed VM scale sets. VMSS is the sole resource-catalog exception: unmanaged references are not supported. orchestration_mode defaults to Flexible.
specification_key selects virtual_machine_specifications, including NIC-owned backend membership.
instances is the requested VMSS-managed capacity, default zero. Individually keyed VMs can instead reference a compatible flexible VMSS.
managed_identity_keys, maintenance_configuration_keys, and capacity_reservation_group_key select their resource catalogs.
zones selects availability zones. Exact Flexible/Uniform composition and capacity constraints await implementation.
- creation_enabled defaults true and combines with enabled_resources.virtual_machine_scale_sets for creation.
- is_existing_resource must remain false. It is retained only to reject legacy BYOR configurations explicitly, rather than silently discarding that attribute and creating a VMSS.
- resource_group_key selects the deployment scope, including an existing resource group; name may use the family naming template.
- location falls back to the root location; tags replaces root tags when supplied. These settings apply only to creation.
Disabled entries may omit identity fields and are unavailable to dependants. Disabling a managed entry can plan its destruction; it does not relinquish management safely.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
data_disk_set_keys selects per-instance data_disk_sets. logical_volume_keys selects OS-specific logical_volumes (and their disk sets); do not select a set both directly and through a volume or reuse LUNs/guest targets.
extension_keys selects a native Windows AD-join profile. deployment_script_keys selects deployment_scripts for explicitly orchestrated operations on current instances, not automatic future scale-out enrollment.
Profiles must match the specification OS; at most one AD-join writer may be selected across both mechanisms. Credentials remain Key Vault references. Custom Script Extension is not used.
Disk sets are templates, not shared writable volumes. Guest disk initialization defaults off and must never format existing disks.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for value in var.virtual_machine_scale_sets : value == null ? false :
      length(value.extension_keys) + length([for script in value.deployment_script_keys : script if try(var.deployment_scripts[script].active_directory_key != "", false)]) <= 1 &&
      alltrue([for script in value.deployment_script_keys : script == null ? false :
        lookup(var.deployment_scripts, script, null) == null ? false :
        lookup(var.virtual_machine_specifications, value.specification_key, null) == null ? false :
        var.deployment_scripts[script].os_type == var.virtual_machine_specifications[value.specification_key].os_type &&
        (!value.creation_enabled || !lookup(var.enabled_resources, "virtual_machine_scale_sets", false) ||
          !lookup(var.enabled_resources, "deployment_scripts", false) || !var.deployment_scripts[script].creation_enabled ||
        contains(local.available_deployment_script_keys, script))
      ])
    ])
    error_message = "VMSS deployment scripts require matching specification OS, available identity/secrets when active, and no competing AD-join writer; future scale-out enrollment is not implied."
  }

  validation {
    condition     = alltrue([for key, value in var.virtual_machine_scale_sets : value == null ? false : trimspace(key) != "" && !value.is_existing_resource])
    error_message = "VMSS must be module-managed: is_existing_resource=true is not supported, even when creation is disabled."
  }
  validation {
    condition = alltrue([
      for value in var.virtual_machine_scale_sets : value == null ? false : (
        !value.creation_enabled || !lookup(var.enabled_resources, "virtual_machine_scale_sets", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "VM scale sets selected for creation require a known resource_group_key."
  }

  validation {
    condition = alltrue([
      for value in var.virtual_machine_scale_sets : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }

  validation {
    condition = alltrue([
      for value in var.virtual_machine_scale_sets : value == null ? false :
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
        (!value.creation_enabled || !lookup(var.enabled_resources, "virtual_machine_scale_sets", false) || contains(local.available_virtual_machine_extension_keys, extension))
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
      for value in var.virtual_machine_scale_sets : value == null ? false :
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
