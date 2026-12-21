variable "data_disk_sets" {
  type = map(object({
    disks = map(object({
      lun                     = number
      disk_size_gb            = number
      caching                 = optional(string, "None")
      disk_access_resource_id = optional(string, "")
      network_access_policy   = optional(string, "DenyAll")
      public_network_access   = optional(string, "Disabled")
      storage_account_type    = optional(string, "Premium_ZRS")
    }))
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable data-disk templates selected by VM/VMSS data_disk_set_keys or through logical_volumes.
Each VM or VMSS instance receives its own newly created disks; reusing a set does not share disk identities or create a clustered shared disk.
disks maps stable aliases to an integer lun (0-63, unique within a set), positive integer disk_size_gb, storage_account_type (default Premium_ZRS), and caching (default None).
Supported types are Standard_LRS, StandardSSD_LRS/ZRS, Premium_LRS/ZRS, PremiumV2_LRS, and UltraSSD_LRS. PremiumV2/Ultra require caching=None and have additional size/region/VM-size constraints not proven by this draft.
public_network_access defaults Disabled; network_access_policy defaults DenyAll. These control VHD import/export, not attached-VM disk I/O. AllowPrivate requires a valid existing Microsoft.Compute/diskAccesses disk_access_resource_id; other policies must omit it. AllowAll requires explicit public access Enabled.
Disk Access and disk must share subscription/region; private import/export and encryption constraints require deployment-time verification. The disk-owning adapter must support these properties; they are not inline VM managedDisk API fields.
No existing disk is attached or formatted by these templates. Regional ZRS support, per-size disk limits, IOPS, throughput, encryption, guest initialization, and disk lifecycle require verified owner support. No silent LRS fallback is permitted.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.data_disk_sets : value == null ? false : value.disks == null ? false :
      trimspace(key) != "" && length(value.disks) > 0 &&
      alltrue([for disk_key, disk in value.disks : disk == null ? false : disk.lun == null || disk.disk_size_gb == null ? false :
        trimspace(disk_key) != "" && disk.lun >= 0 && disk.lun <= 63 && floor(disk.lun) == disk.lun &&
        disk.disk_size_gb > 0 && floor(disk.disk_size_gb) == disk.disk_size_gb &&
        contains(["None", "ReadOnly", "ReadWrite"], disk.caching) &&
        contains(["Standard_LRS", "StandardSSD_LRS", "StandardSSD_ZRS", "Premium_LRS", "Premium_ZRS", "PremiumV2_LRS", "UltraSSD_LRS"], disk.storage_account_type) &&
        (!contains(["PremiumV2_LRS", "UltraSSD_LRS"], disk.storage_account_type) || disk.caching == "None") &&
        contains(["Disabled", "Enabled"], disk.public_network_access) &&
        contains(["DenyAll", "AllowPrivate", "AllowAll"], disk.network_access_policy) &&
        (disk.network_access_policy == "AllowPrivate" ?
          can(provider::azapi::parse_resource_id("Microsoft.Compute/diskAccesses", disk.disk_access_resource_id)) :
        disk.disk_access_resource_id == "") &&
        (disk.network_access_policy != "AllowAll" || disk.public_network_access == "Enabled")
      ]) &&
      length(distinct([for disk in value.disks : disk == null ? null : disk.lun])) == length(value.disks)
    ])
    error_message = "Disk sets require distinct integer LUNs, positive capacities, supported SKU/caching, and consistent explicit import/export access."
  }
}
