variable "virtual_machine_specifications" {
  type = map(object({
    admin_username = string
    image_reference = object({
      offer     = string
      publisher = string
      sku       = string
      version   = optional(string, "latest")
    })
    network_interfaces = map(object({
      ip_configurations = map(object({
        application_gateway_backend_pools = optional(map(object({
          application_gateway_key = string
          backend_pool_key        = string
        })), {})
        application_security_group_keys = optional(set(string), [])
        load_balancer_backend_pools = optional(map(object({
          backend_pool_key  = string
          load_balancer_key = string
        })), {})
        primary            = optional(bool, false)
        private_ip_address = optional(string, "")
        subnet_key         = string
      }))
      accelerated_networking_enabled = optional(bool, false)
      primary                        = optional(bool, false)
    }))
    os_disk = object({
      caching                 = optional(string, "ReadWrite")
      disk_access_resource_id = optional(string, "")
      disk_size_gb            = optional(number)
      network_access_policy   = optional(string, "DenyAll")
      public_network_access   = optional(string, "Disabled")
      storage_account_type    = optional(string, "Premium_ZRS")
    })
    os_type         = string
    vm_size         = string
    ssh_public_keys = optional(set(string), [])
  }))
  default     = {}
  description = <<DESCRIPTION
Draft reusable VM/VMSS specifications, keyed by stable aliases. These are configuration profiles, not Azure resources.
- admin_username, os_type (Linux/Windows), and ssh_public_keys describe authentication metadata; never place passwords or private keys here.
  Secure password delivery for Windows/password-based scenarios is not included in this draft.
- image_reference supplies publisher, offer, sku, and version; vm_size selects compute size.
- os_disk defaults to Premium_ZRS and ReadWrite caching, with optional positive integer disk_size_gb. Explicit LRS override is required where ZRS is unsupported; disk ZRS does not automatically fail over the VM.
- os_disk.public_network_access defaults Disabled; network_access_policy defaults DenyAll. AllowPrivate requires an existing disk_access_resource_id; AllowAll requires explicit public access Enabled. These control VHD import/export, not attached-disk I/O.
- The disk owner must implement import/export restrictions through a verified managed-disk interface; these properties are not inline VM/VMSS managedDisk fields. Regional/VM-size support remains a deployment prerequisite.
- network_interfaces is keyed by NIC alias with primary and accelerated_networking_enabled flags.
  ip_configurations is keyed by IP-config alias, with primary, subnet_key, and optional private_ip_address.
  application_security_group_keys selects ASGs.
  load_balancer_backend_pools and application_gateway_backend_pools contain resource/pool-key pairs.
  Membership belongs to that specific NIC IP configuration through the VM/VMSS owner's supported AVM interface.
  Referencing a BYOR VM does not authorize mutation of its NICs; VMSS is managed-only.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for key, value in var.virtual_machine_specifications : value == null ? false : value.os_disk == null ? false :
      trimspace(key) != "" && contains(["Linux", "Windows"], value.os_type) &&
      contains(["None", "ReadOnly", "ReadWrite"], value.os_disk.caching) &&
      contains(["Standard_LRS", "StandardSSD_LRS", "StandardSSD_ZRS", "Premium_LRS", "Premium_ZRS"], value.os_disk.storage_account_type) &&
      (value.os_disk.disk_size_gb == null ? true : value.os_disk.disk_size_gb > 0 && floor(value.os_disk.disk_size_gb) == value.os_disk.disk_size_gb) &&
      contains(["Disabled", "Enabled"], value.os_disk.public_network_access) &&
      contains(["DenyAll", "AllowPrivate", "AllowAll"], value.os_disk.network_access_policy) &&
      (value.os_disk.network_access_policy == "AllowPrivate" ?
        can(provider::azapi::parse_resource_id("Microsoft.Compute/diskAccesses", value.os_disk.disk_access_resource_id)) :
      value.os_disk.disk_access_resource_id == "") &&
      (value.os_disk.network_access_policy != "AllowAll" || value.os_disk.public_network_access == "Enabled")
    ])
    error_message = "VM specifications require Linux/Windows and supported OS-disk SKU/caching/capacity with consistent explicit import/export access."
  }
}
