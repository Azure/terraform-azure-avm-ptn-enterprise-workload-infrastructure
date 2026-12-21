variable "virtual_machine_extensions" {
  type = map(object({
    active_directory_key = string
    join_user            = string
    os_type              = optional(string, "Windows")
    protected_settings_secret = object({
      key_vault_key  = string
      secret_name    = string
      secret_version = string
    })
    computer_ou_path = optional(string, "")
    windows = optional(object({
      join_options = optional(number, 3)
      restart      = optional(bool, true)
    }), {})
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable native Windows AD DS domain-join extension profiles selected by VM/VMSS extension_keys.
active_directory_key selects shared domain metadata; join_user is the nonsecret join-account name. computer_ou_path overrides the domain's OU when non-empty.
os_type must be Windows. Linux guest operations use deployment_scripts, not Custom Script Extension.
Windows uses Microsoft.Compute/JsonADDomainExtension; windows.restart defaults true and join_options defaults 3 (join domain/create account). The protected-settings secret must contain the extension's Password JSON property.
protected_settings_secret references a Key Vault catalog entry and versioned secret name/version; it contains the appropriate extension protected-settings JSON, not a plaintext input value. The future adapter must use protectedSettingsFromKeyVault without reading the secret into Terraform state.
Windows secret permissions must be verified by the eventual owner adapter; these descriptors do not execute guest code or prove domain/secret readiness.
Only one domain-join profile may be selected per VM/VMSS. Unmanaged VMs cannot request extensions. Entra login is not AD DS domain joining.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.virtual_machine_extensions : value == null ? false :
      value.protected_settings_secret == null ? false :
      trimspace(key) != "" && try(trimspace(value.join_user) != "", false) &&
      lookup(var.active_directory_configurations, value.active_directory_key == null ? "" : value.active_directory_key, null) != null &&
      lookup(var.key_vaults, value.protected_settings_secret.key_vault_key == null ? "" : value.protected_settings_secret.key_vault_key, null) != null &&
      can(regex("^[A-Za-z0-9-]{1,127}$", value.protected_settings_secret.secret_name)) &&
      can(regex("^[A-Fa-f0-9]{32}$", value.protected_settings_secret.secret_version)) &&
      value.os_type == "Windows" &&
      value.windows.join_options > 0 && value.windows.join_options <= 4294967295 && floor(value.windows.join_options) == value.windows.join_options
    ])
    error_message = "Native domain-join extension profiles require Windows, known AD/Key Vault keys, a versioned secret reference, and positive integer Windows join options."
  }
}
