locals {
  data_disk_set_luns = {
    for key, value in var.data_disk_sets : key => value == null ? [] : value.disks == null ? [] : [
      for disk in value.disks : disk == null ? null : disk.lun
    ]
  }
}
