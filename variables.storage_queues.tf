variable "storage_queues" {
  type = map(object({
    storage_account_keys = set(string)
    creation_enabled     = optional(bool, true)
    metadata             = optional(map(string), {})
    name                 = optional(string, "")
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable queue definitions fanned out through storage_account_keys to managed Standard StorageV2 accounts.
name defaults to the map key and must be 3-63 lowercase letters/digits/single hyphens, beginning/ending with a letter/digit. metadata is optional.
creation_enabled combines with storage_queues/storage_accounts family/account gates; existing account references cannot receive queues. Children remain owned by the account's AVM module.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.storage_queues : value == null ? false : value.storage_account_keys == null ? false :
      trimspace(key) != "" && length(value.storage_account_keys) > 0 &&
      can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", value.name == "" ? key : value.name)) &&
      length(value.name == "" ? key : value.name) >= 3 && length(value.name == "" ? key : value.name) <= 63 &&
      alltrue([for account in value.storage_account_keys : account == null ? false :
        lookup(var.storage_accounts, account, null) == null ? false :
        var.storage_accounts[account].account_kind == "StorageV2" && var.storage_accounts[account].account_tier == "Standard" &&
        !var.storage_accounts[account].is_existing_resource &&
      (!value.creation_enabled || !lookup(var.enabled_resources, "storage_queues", false) || !lookup(var.enabled_resources, "storage_accounts", false) || var.storage_accounts[account].creation_enabled)])
    ])
    error_message = "Queues require a DNS-compatible 3-63 character name and non-empty keys selecting managed Standard StorageV2 accounts available for creation."
  }
  validation {
    condition = alltrue([
      for key, value in var.storage_queues : value == null ? false : value.storage_account_keys == null ? false :
      !value.creation_enabled ? true : alltrue([
        for account in value.storage_account_keys : account == null ? false : length([
          for other_key, other in var.storage_queues : other_key if other == null ? false : other.storage_account_keys == null ? false :
          other.creation_enabled && contains(other.storage_account_keys, account) && (other.name == "" ? other_key : other.name) == (value.name == "" ? key : value.name)
        ]) == 1
      ])
    ])
    error_message = "Queue definitions must not create the same name twice in one storage account."
  }
}
