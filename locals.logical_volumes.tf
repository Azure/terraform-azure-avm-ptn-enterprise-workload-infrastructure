locals {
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
}
