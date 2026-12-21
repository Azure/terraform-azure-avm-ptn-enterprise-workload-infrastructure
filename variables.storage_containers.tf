variable "storage_containers" {
  type = map(object({
    storage_account_keys = set(string)
    creation_enabled     = optional(bool, true)
    metadata             = optional(map(string), {})
    name                 = optional(string, "")
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable private blob-container definitions. storage_account_keys fans the definition out to managed StorageV2, BlobStorage, or BlockBlobStorage accounts.
name defaults to the map key and must be 3-63 lowercase letters/digits/single hyphens, beginning/ending with a letter/digit. Reserved system-container names are not modeled.
creation_enabled and the storage_containers/storage_accounts family/account gates control creation; metadata is optional. Public blob access is not exposed.
Existing account references cannot receive children. The owning storage AVM module must create children; this map is not independent ownership of an account.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.storage_containers : value == null ? false : value.storage_account_keys == null ? false :
      trimspace(key) != "" && length(value.storage_account_keys) > 0 &&
      can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", value.name == "" ? key : value.name)) &&
      length(value.name == "" ? key : value.name) >= 3 && length(value.name == "" ? key : value.name) <= 63 &&
      alltrue([for account in value.storage_account_keys : account == null ? false :
        lookup(var.storage_accounts, account, null) == null ? false :
        contains(["StorageV2", "BlobStorage", "BlockBlobStorage"], var.storage_accounts[account].account_kind) &&
        !var.storage_accounts[account].is_existing_resource &&
      (!value.creation_enabled || !lookup(var.enabled_resources, "storage_containers", false) || !lookup(var.enabled_resources, "storage_accounts", false) || var.storage_accounts[account].creation_enabled)])
    ])
    error_message = "Containers require a DNS-compatible 3-63 character name and non-empty keys selecting managed blob-capable accounts available for creation."
  }
  validation {
    condition = alltrue([
      for key, value in var.storage_containers : value == null ? false : value.storage_account_keys == null ? false :
      !value.creation_enabled ? true : alltrue([
        for account in value.storage_account_keys : account == null ? false : length([
          for other_key, other in var.storage_containers : other_key if other == null ? false : other.storage_account_keys == null ? false :
          other.creation_enabled && contains(other.storage_account_keys, account) && (other.name == "" ? other_key : other.name) == (value.name == "" ? key : value.name)
        ]) == 1
      ])
    ])
    error_message = "Container definitions must not create the same name twice in one storage account."
  }
}
