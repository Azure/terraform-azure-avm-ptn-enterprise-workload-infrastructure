locals {
  available_deployment_script_keys = toset([
    for key, value in var.deployment_scripts : key if value == null ? false :
    try(var.managed_identities[value.managed_identity_key].is_existing_resource ||
    (var.managed_identities[value.managed_identity_key].creation_enabled && lookup(var.enabled_resources, "managed_identities", false)), false) &&
    (value.credential_secret == null ? true :
      try(var.key_vaults[value.credential_secret.key_vault_key].is_existing_resource ||
    (var.key_vaults[value.credential_secret.key_vault_key].creation_enabled && lookup(var.enabled_resources, "key_vaults", false)), false))
  ])
  available_virtual_machine_extension_keys = toset([
    for key, value in var.virtual_machine_extensions : key if value == null ? false : value.protected_settings_secret == null ? false :
    try(var.key_vaults[value.protected_settings_secret.key_vault_key].is_existing_resource ||
    (var.key_vaults[value.protected_settings_secret.key_vault_key].creation_enabled && lookup(var.enabled_resources, "key_vaults", false)), false)
  ])
  data_disk_set_luns = {
    for key, value in var.data_disk_sets : key => value == null ? [] : value.disks == null ? [] : [
      for disk in value.disks : disk == null ? null : disk.lun
    ]
  }
  logical_volume_luns = {
    for key, value in var.logical_volumes : key => value == null ? [] : try(local.data_disk_set_luns[value.data_disk_set_key], [])
  }
  logical_volume_targets = {
    for key, value in var.logical_volumes : key => value == null ? key : (
      value.linux != null ? try(join("/", compact(split("/", value.linux.mount_path))), key) :
      value.windows != null ? lower(value.windows.drive_letter == null ? key : value.windows.drive_letter) : key
    )
  }
  logical_volume_guest_names = {
    for key, value in var.logical_volumes : key => value == null ? key : (
      value.linux != null ? value.linux.volume_group_name :
      value.windows != null ? lower(value.windows.pool_name == null ? key : value.windows.pool_name) : key
    )
  }
  available_ddos_protection_plan_keys = toset([
    for key, value in var.ddos_protection_plans : key if value == null ? false :
    value.is_existing_resource || (value.creation_enabled && lookup(var.enabled_resources, "ddos_protection_plans", false))
  ])
  associable_network_security_perimeter_profile_keys = toset([
    for key, value in var.network_security_perimeter_profiles : key if value == null ? false :
    lookup(var.network_security_perimeters, value.network_security_perimeter_key, null) == null ? false :
    !var.network_security_perimeters[value.network_security_perimeter_key].is_existing_resource &&
    var.network_security_perimeters[value.network_security_perimeter_key].creation_enabled &&
    lookup(var.enabled_resources, "network_security_perimeters", false) &&
    (value.is_existing_resource || (value.creation_enabled && lookup(var.enabled_resources, "network_security_perimeter_profiles", false)))
  ])
  available_private_link_dns_zone_keys = toset([
    for key, value in var.private_link_dns_zones : key if value == null ? false :
    value.is_existing_resource || (value.creation_enabled && lookup(var.enabled_resources, "private_link_dns_zones", false))
  ])
  public_ip_identities = {
    for key, value in var.public_ip_addresses : key => value == null ? key : (
      value.name == "" || lookup(var.resource_groups, value.resource_group_key, null) == null ? key : (
        var.resource_groups[value.resource_group_key].name == "" ||
        lookup(var.subscriptions, var.resource_groups[value.resource_group_key].subscription_key, null) == null ? key :
        lower("${var.subscriptions[var.resource_groups[value.resource_group_key].subscription_key]}/${var.resource_groups[value.resource_group_key].name}/${value.name}")
      )
    )
  }
  virtual_network_identities = {
    for key, value in var.virtual_networks : key => value == null ? key : (
      value.name == "" || lookup(var.resource_groups, value.resource_group_key, null) == null ? key :
      var.resource_groups[value.resource_group_key].name == "" ||
      lookup(var.subscriptions, var.resource_groups[value.resource_group_key].subscription_key, null) == null ? key :
      lower("${var.subscriptions[var.resource_groups[value.resource_group_key].subscription_key]}/${var.resource_groups[value.resource_group_key].name}/${value.name}")
    )
  }
}
