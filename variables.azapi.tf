variable "ignore_body_changes" {
  type = object({
    resources_resource_groups = optional(object({
      resources_resource_groups = optional(list(string), [])
    }), {})
    authorization_locks = optional(object({
      authorization_locks = optional(list(string), [])
    }), {})
    network_virtual_networks = optional(object({
      virtual_networks = optional(list(string), [])
      virtual_networks_subnets = optional(object({
        virtual_networks_subnets = optional(list(string), [])
      }), {})
      virtual_networks_virtual_network_peerings = optional(object({
        virtual_networks_virtual_network_peerings = optional(list(string), [])
      }), {})
    }), {})
  })
  default     = {}
  description = <<DESCRIPTION
Body-relative dot paths ignored after apply. Ignored configuration is not sent to Azure until its path is removed.
- resources_resource_groups.resources_resource_groups: resource-group bridge paths.
- authorization_locks.authorization_locks: internal lock-helper paths.
- network_virtual_networks.virtual_networks: VNet paths.
- network_virtual_networks.virtual_networks_subnets.virtual_networks_subnets: paths passed to every owned subnet.
- network_virtual_networks.virtual_networks_virtual_network_peerings.virtual_networks_virtual_network_peerings: the pinned VNet module's peering slot, reserved while peering composition remains unwired.
The nested VNet field names follow the published module's interface.
DESCRIPTION
  nullable    = false
}

variable "resource_types" {
  type = object({
    network_virtual_networks_subnets = optional(string, "Microsoft.Network/virtualNetworks/subnets@2024-07-01")
    resources_resource_groups = optional(object({
      resources_resource_groups = optional(string)
    }), {})
    authorization_locks = optional(object({
      authorization_locks = optional(string)
    }), {})
  })
  default     = {}
  description = "AzAPI type/version overrides: network_virtual_networks_subnets for existing-subnet reads, resources_resource_groups.resources_resource_groups for the group helper, and authorization_locks.authorization_locks for the lock helper. Helper defaults belong to each child. The published VNet module does not expose a resource_types interface."
  nullable    = false
}

variable "retry" {
  type = object({
    error_message_regex  = optional(list(string), ["409 Conflict", "AnotherOperationInProgress", "ReferencedResourceNotProvisioned", "ScopeLocked"])
    interval_seconds     = optional(number)
    max_interval_seconds = optional(number)
  })
  default     = {}
  description = "Shared retry options cascaded to foundation modules, created subnets, and existing-subnet reads. error_message_regex defaults to 409 Conflict, AnotherOperationInProgress, ReferencedResourceNotProvisioned, and ScopeLocked; interval_seconds and max_interval_seconds retain provider defaults."
  nullable    = false
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default     = {}
  description = "Shared create, read, update, and delete operation timeouts as Go duration strings, cascaded to foundation modules and their created subnets. Existing-subnet lookups use read only. Unspecified fields retain downstream defaults."
  nullable    = false
}
