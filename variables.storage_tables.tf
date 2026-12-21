variable "storage_tables" {
  type = map(object({
    storage_account_keys = set(string)
    creation_enabled     = optional(bool, true)
    name                 = optional(string, "")
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable table definitions fanned out through storage_account_keys to managed Standard StorageV2 accounts.
name defaults to the map key and must be 3-63 alphanumeric characters beginning with a letter. Names are case-insensitive.
creation_enabled combines with storage_tables/storage_accounts family/account gates; existing account references cannot receive tables. Children remain owned by the account's AVM module.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.storage_tables : value == null ? false : value.storage_account_keys == null ? false :
      trimspace(key) != "" && length(value.storage_account_keys) > 0 &&
      can(regex("^[A-Za-z][A-Za-z0-9]{2,62}$", value.name == "" ? key : value.name)) &&
      alltrue([for account in value.storage_account_keys : account == null ? false :
        lookup(var.storage_accounts, account, null) == null ? false :
        var.storage_accounts[account].account_kind == "StorageV2" && var.storage_accounts[account].account_tier == "Standard" &&
        !var.storage_accounts[account].is_existing_resource &&
      (!value.creation_enabled || !lookup(var.enabled_resources, "storage_tables", false) || !lookup(var.enabled_resources, "storage_accounts", false) || var.storage_accounts[account].creation_enabled)])
    ])
    error_message = "Tables require an alphanumeric 3-63 character name beginning with a letter and non-empty keys selecting managed Standard StorageV2 accounts available for creation."
  }
  validation {
    condition = alltrue([
      for key, value in var.storage_tables : value == null ? false : value.storage_account_keys == null ? false :
      !value.creation_enabled ? true : alltrue([
        for account in value.storage_account_keys : account == null ? false : length([
          for other_key, other in var.storage_tables : other_key if other == null ? false : other.storage_account_keys == null ? false :
          other.creation_enabled && contains(other.storage_account_keys, account) && lower(other.name == "" ? other_key : other.name) == lower(value.name == "" ? key : value.name)
        ]) == 1
      ])
    ])
    error_message = "Table definitions must not create the same case-insensitive name twice in one storage account."
  }
}
