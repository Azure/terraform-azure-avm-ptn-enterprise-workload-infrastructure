locals {
  available_virtual_machine_extension_keys = toset([
    for key, value in var.virtual_machine_extensions : key if value == null ? false : value.protected_settings_secret == null ? false :
    try(var.key_vaults[value.protected_settings_secret.key_vault_key].is_existing_resource ||
    (var.key_vaults[value.protected_settings_secret.key_vault_key].creation_enabled && lookup(var.enabled_resources, "key_vaults", false)), false)
  ])
}
