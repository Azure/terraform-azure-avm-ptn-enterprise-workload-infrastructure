variable "logical_volumes" {
  type = map(object({
    data_disk_set_key      = string
    initialize_empty_disks = optional(bool, false)
    layout                 = optional(string, "Striped")
    linux = optional(object({
      logical_volume_name = string
      mount_path          = string
      volume_group_name   = string
      filesystem          = optional(string, "xfs")
    }))
    windows = optional(object({
      drive_letter      = string
      pool_name         = string
      virtual_disk_name = string
      filesystem        = optional(string, "NTFS")
    }))
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable guest-volume descriptors selected by VM/VMSS logical_volume_keys. data_disk_set_key selects newly created per-instance data disks.
Exactly one OS-specific object is required: Linux describes LVM volume_group_name/logical_volume_name, absolute non-root mount_path, and xfs/ext4 filesystem; Windows describes Storage Spaces pool_name/virtual_disk_name, drive_letter D-Z, and NTFS/ReFS filesystem.
layout is Striped (default, at least two disks) or Linear. Striping/RAID0 improves aggregate performance but adds no redundancy; disk-level ZRS does not make the guest volume a backup.
initialize_empty_disks defaults false. Future guest initialization requires explicit true and verified empty module-created disks; never format an existing filesystem, attached external disk, OS disk, or unrelated LUN.
Declaring a volume selects its disk set even when initialization is disabled. Disk-set reuse produces independent per-instance volumes, never one writable volume shared across instances.
Guest automation is not implemented. Future Linux LVM/Windows Storage Spaces adapters must be idempotent, identify exact LUNs, avoid occupied mount points/drive letters and duplicate volume writers, and validate VM-size/storage limits.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.logical_volumes : value == null ? false : value.data_disk_set_key == null ? false :
      trimspace(key) != "" && ((value.linux != null) != (value.windows != null)) &&
      contains(["Striped", "Linear"], value.layout) &&
      (lookup(var.data_disk_sets, value.data_disk_set_key, null) == null ? false :
        var.data_disk_sets[value.data_disk_set_key].disks == null ? false :
      value.layout != "Striped" || length(var.data_disk_sets[value.data_disk_set_key].disks) >= 2) &&
      (value.linux == null ? true :
        can(regex("^[A-Za-z0-9][A-Za-z0-9+_.-]{0,126}$", value.linux.volume_group_name)) &&
        can(regex("^[A-Za-z0-9][A-Za-z0-9+_.-]{0,126}$", value.linux.logical_volume_name)) &&
        (value.linux.mount_path == null ? false : startswith(value.linux.mount_path, "/") && value.linux.mount_path != "/" && !contains(split("/", value.linux.mount_path), "..")) &&
      contains(["xfs", "ext4"], value.linux.filesystem)) &&
      (value.windows == null ? true :
        can(regex("^[D-Z]$", value.windows.drive_letter)) && try(trimspace(value.windows.pool_name) != "", false) &&
      try(trimspace(value.windows.virtual_disk_name) != "", false) && contains(["NTFS", "ReFS"], value.windows.filesystem))
    ])
    error_message = "Logical volumes require a known disk set, matching Linux/Windows configuration, valid names/filesystem/target, and at least two disks for striping."
  }
}
