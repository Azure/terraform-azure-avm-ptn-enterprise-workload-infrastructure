variable "storage_file_shares" {
  type = map(object({
    storage_account_keys         = set(string)
    access_tier                  = optional(string, "")
    creation_enabled             = optional(bool, true)
    enabled_protocol             = optional(string, "SMB")
    metadata                     = optional(map(string), {})
    name                         = optional(string, "")
    provisioned_iops             = optional(number)
    provisioned_throughput_mibps = optional(number)
    quota_gib                    = optional(number, 100)
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable classic Azure Files shares fanned out through storage_account_keys to managed StorageV2 or FileStorage accounts.
name defaults to the key and uses the same 3-63 character lowercase/single-hyphen rules as containers. creation_enabled combines with storage_file_shares/storage_accounts family/account gates; metadata is optional.
enabled_protocol selects SMB or NFS. This draft supports NFS only on Premium FileStorage with LRS/ZRS; HDD NFS preview is not modeled. NFS does not consume SMB authentication profiles.
quota_gib is a positive integer up to 262144 GiB (v1/paygo at most 102400). Azure imposes additional protocol, SKU, and regional limits.
access_tier is optional: paygo supports TransactionOptimized/Hot/Cool; provisioned_v1 supports Premium. Omit it for provisioned_v2.
provisioned_iops and provisioned_throughput_mibps are optional positive integers only for provisioned_v2. Actual permitted values depend on SKU, quota, and region and require deployment-time verification.
FileStorage billing/SKU compatibility is declared on the account. AD/Entra SMB configuration is selected there through azure_files_authentication_key; it does not perform external domain join.
Existing account references cannot receive shares. The account-owning AVM module must implement child creation.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.storage_file_shares : value == null ? false : value.storage_account_keys == null ? false :
      trimspace(key) != "" && length(value.storage_account_keys) > 0 &&
      can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", value.name == "" ? key : value.name)) &&
      length(value.name == "" ? key : value.name) >= 3 && length(value.name == "" ? key : value.name) <= 63 &&
      contains(["SMB", "NFS"], value.enabled_protocol) &&
      floor(value.quota_gib) == value.quota_gib && value.quota_gib > 0 && value.quota_gib <= 262144 &&
      (value.provisioned_iops == null ? true : floor(value.provisioned_iops) == value.provisioned_iops && value.provisioned_iops > 0) &&
      (value.provisioned_throughput_mibps == null ? true : floor(value.provisioned_throughput_mibps) == value.provisioned_throughput_mibps && value.provisioned_throughput_mibps > 0) &&
      alltrue([for account in value.storage_account_keys : account == null ? false :
        lookup(var.storage_accounts, account, null) == null ? false :
        contains(["StorageV2", "FileStorage"], var.storage_accounts[account].account_kind) &&
        !var.storage_accounts[account].is_existing_resource &&
        (!value.creation_enabled || !lookup(var.enabled_resources, "storage_file_shares", false) || !lookup(var.enabled_resources, "storage_accounts", false) || var.storage_accounts[account].creation_enabled) &&
        (value.enabled_protocol != "NFS" || (
          var.storage_accounts[account].account_kind == "FileStorage" &&
          var.storage_accounts[account].account_tier == "Premium" &&
        contains(["LRS", "ZRS"], var.storage_accounts[account].account_replication_type))) &&
        (var.storage_accounts[account].file_share_billing_model == "provisioned_v2" ? value.access_tier == "" :
          value.provisioned_iops == null && value.provisioned_throughput_mibps == null && value.quota_gib <= 102400 &&
      (value.access_tier == "" || contains(var.storage_accounts[account].file_share_billing_model == "paygo" ? ["TransactionOptimized", "Hot", "Cool"] : ["Premium"], value.access_tier)))])
    ])
    error_message = "File shares require valid names/accounts, compatible protocol/tier/billing, positive integer capacity/performance, and no mutations of existing account references."
  }

  validation {
    condition = alltrue([
      for key, value in var.storage_file_shares : value == null ? false : value.storage_account_keys == null ? false :
      !value.creation_enabled ? true : alltrue([
        for account in value.storage_account_keys : account == null ? false : length([
          for other_key, other in var.storage_file_shares : other_key if other == null ? false : other.storage_account_keys == null ? false :
          other.creation_enabled && contains(other.storage_account_keys, account) && (other.name == "" ? other_key : other.name) == (value.name == "" ? key : value.name)
        ]) == 1
      ])
    ])
    error_message = "File-share definitions must not create the same name twice in one storage account."
  }
}

variable "azure_files_authentication" {
  type = map(object({
    active_directory_key           = optional(string, "")
    default_share_level_permission = optional(string, "None")
    directory_type                 = optional(string, "AADKERB")
    storage_sid                    = optional(string, "")
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft Azure Files SMB identity profiles selected by storage_accounts[*].azure_files_authentication_key.
directory_type selects AD, AADDS, or AADKERB (default); default_share_level_permission is None, StorageFileDataSmbShareReader/Contributor/ElevatedContributor.
active_directory_key selects shared active_directory_configurations metadata. AD requires it, complete domain GUID/SID/forest/NetBIOS metadata, and this account's storage_sid.
AD authentication profiles are account-specific because storage_sid identifies one storage account; do not reuse an AD profile across accounts. Shared domain metadata remains reusable by all Files/VM extension profiles.
AADDS omits the domain key and storage SID. AADKERB may select domain GUID/name metadata but must omit storage_sid.
External AD account creation/domain join, SPNs, key synchronization, directory synchronization, share/directory ACLs, and tenant readiness remain prerequisites. This input contains no credentials.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.azure_files_authentication : value == null ? false :
      trimspace(key) != "" && contains(["AD", "AADDS", "AADKERB"], value.directory_type) &&
      contains(["None", "StorageFileDataSmbShareReader", "StorageFileDataSmbShareContributor", "StorageFileDataSmbShareElevatedContributor"], value.default_share_level_permission) &&
      (value.directory_type == "AADDS" ? value.active_directory_key == "" && value.storage_sid == "" :
        value.active_directory_key == "" ? value.directory_type == "AADKERB" && value.storage_sid == "" :
        lookup(var.active_directory_configurations, value.active_directory_key, null) == null ? false :
        var.active_directory_configurations[value.active_directory_key].domain_guid != "" &&
        (value.directory_type == "AADKERB" ? value.storage_sid == "" :
          var.active_directory_configurations[value.active_directory_key].domain_sid != "" &&
          trimspace(var.active_directory_configurations[value.active_directory_key].forest_name) != "" &&
          var.active_directory_configurations[value.active_directory_key].netbios_domain_name != "" &&
      can(regex("^S-1-[0-9]+(-[0-9]+)+$", value.storage_sid))))
    ])
    error_message = "Files AD profiles require complete shared domain metadata and an account-specific storage SID; AADDS omits both, and AADKERB omits the storage SID."
  }
}
