locals {
  available_deployment_script_keys = toset([
    for key, value in var.deployment_scripts : key if value == null ? false :
    try(var.managed_identities[value.managed_identity_key].is_existing_resource ||
    (var.managed_identities[value.managed_identity_key].creation_enabled && lookup(var.enabled_resources, "managed_identities", false)), false) &&
    (value.credential_secret == null ? true :
      try(var.key_vaults[value.credential_secret.key_vault_key].is_existing_resource ||
    (var.key_vaults[value.credential_secret.key_vault_key].creation_enabled && lookup(var.enabled_resources, "key_vaults", false)), false))
  ])
}
