variable "virtual_network_peerings" {
  type = map(object({
    local_virtual_network_key      = string
    remote_virtual_network_key     = string
    creation_enabled               = optional(bool, true)
    create_reverse_peering         = optional(bool, true)
    local_name                     = optional(string, "")
    remote_name                    = optional(string, "")
    peer_complete_virtual_networks = optional(bool, true)
    only_ipv6                      = optional(bool, false)
    local_subnet_keys              = optional(set(string), [])
    remote_subnet_keys             = optional(set(string), [])
    local_settings = optional(object({
      allow_virtual_network_access = optional(bool, true)
      allow_forwarded_traffic      = optional(bool, false)
      allow_gateway_transit        = optional(bool, false)
      use_remote_gateways          = optional(bool, false)
    }), {})
    remote_settings = optional(object({
      allow_virtual_network_access = optional(bool, true)
      allow_forwarded_traffic      = optional(bool, false)
      allow_gateway_transit        = optional(bool, false)
      use_remote_gateways          = optional(bool, false)
    }), {})
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft key-based VNet peering pairs. creation_enabled combines with enabled_resources.virtual_network_peerings, independently of whether either VNet is managed here.
local_virtual_network_key and remote_virtual_network_key select distinct available VNets. Creating peerings is the sole exception permitting children on an unmanaged resource parent; it does not authorize VNet/subnet property writes.
create_reverse_peering defaults true. Each direction has independent local_settings/remote_settings; the reverse direction swaps local/remote subnet selections. When false, remote direction creation/settings are not applied, and connectivity needs a separately owned reciprocal link.
local_name/remote_name override names; otherwise derive directional names from the pair key. One enabled pair definition per VNet pair prevents competing full-VNet/subnet peering writers.
peer_complete_virtual_networks defaults true and requires empty subnet-key sets. False selects subnet peering with non-empty local_subnet_keys and remote_subnet_keys belonging to the respective VNets (at most 200 per side). only_ipv6 restricts the peering to IPv6.
Subnet peering uses VNet peering ARM resources, not independent subnet resources. It requires subscription allowlisting and supported VM generations; Azure routing/overlap/aggregate-subnet limits require deployment-time verification. Changing peering mode requires replacement.
Settings default to allowing VNet access only; forwarded traffic, gateway transit, and remote-gateway use are explicit opt-ins. Existing peering links require an explicit state/import handoff, not automatic adoption.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.virtual_network_peerings : value == null ? false :
      value.local_virtual_network_key == null || value.remote_virtual_network_key == null ? false :
      trimspace(key) != "" && value.local_virtual_network_key != value.remote_virtual_network_key &&
      lookup(var.virtual_networks, value.local_virtual_network_key, null) != null &&
      lookup(var.virtual_networks, value.remote_virtual_network_key, null) != null &&
      (value.peer_complete_virtual_networks ?
        length(value.local_subnet_keys) == 0 && length(value.remote_subnet_keys) == 0 :
        length(value.local_subnet_keys) > 0 && length(value.local_subnet_keys) <= 200 &&
      length(value.remote_subnet_keys) > 0 && length(value.remote_subnet_keys) <= 200) &&
      !(value.local_settings.allow_gateway_transit && value.local_settings.use_remote_gateways) &&
      !(value.remote_settings.allow_gateway_transit && value.remote_settings.use_remote_gateways) &&
      (!value.create_reverse_peering || (
        (!value.local_settings.use_remote_gateways || value.remote_settings.allow_gateway_transit) &&
      (!value.remote_settings.use_remote_gateways || value.local_settings.allow_gateway_transit)))
    ])
    error_message = "Peering pairs require distinct known VNets, consistent full/subnet selections, and compatible directional gateway settings."
  }
  validation {
    condition = alltrue([
      for value in var.virtual_network_peerings : value == null ? false :
      alltrue([for side in [
        { vnet = value.local_virtual_network_key, subnets = value.local_subnet_keys },
        { vnet = value.remote_virtual_network_key, subnets = value.remote_subnet_keys }
        ] : side.vnet == null ? false : lookup(var.virtual_networks, side.vnet, null) == null ? false :
        (!value.creation_enabled || !lookup(var.enabled_resources, "virtual_network_peerings", false) ||
          var.virtual_networks[side.vnet].is_existing_resource ||
        (var.virtual_networks[side.vnet].creation_enabled && lookup(var.enabled_resources, "virtual_networks", false))) &&
        alltrue([for subnet in side.subnets : subnet == null ? false : lookup(var.subnets, subnet, null) == null ? false :
          var.subnets[subnet].virtual_network_key == side.vnet &&
          (!value.creation_enabled || !lookup(var.enabled_resources, "virtual_network_peerings", false) ||
          var.subnets[subnet].is_existing_resource || (var.subnets[subnet].creation_enabled && lookup(var.enabled_resources, "subnets", false)))
        ])
      ])
    ])
    error_message = "Active peerings require available VNets/subnets, and subnet keys must belong to the correct VNet side."
  }
  validation {
    condition = alltrue([
      for key, value in var.virtual_network_peerings : value == null ? false :
      !value.creation_enabled || !lookup(var.enabled_resources, "virtual_network_peerings", false) ? true :
      try(local.virtual_network_identities[value.local_virtual_network_key] != local.virtual_network_identities[value.remote_virtual_network_key], false) &&
      length([
        for other in var.virtual_network_peerings : other if other == null ? false : !other.creation_enabled ? false :
        try(toset([local.virtual_network_identities[other.local_virtual_network_key], local.virtual_network_identities[other.remote_virtual_network_key]]) ==
        toset([local.virtual_network_identities[value.local_virtual_network_key], local.virtual_network_identities[value.remote_virtual_network_key]]), false)
      ]) == 1
    ])
    error_message = "Only one active peering-pair definition is allowed per distinct VNet pair, including explicitly named aliases of the same VNets."
  }
}
