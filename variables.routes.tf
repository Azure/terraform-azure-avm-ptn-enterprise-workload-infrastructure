variable "routes" {
  type = map(object({
    address_prefix         = string
    next_hop_type          = string
    name                   = optional(string, "")
    next_hop_in_ip_address = optional(string, "")
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable route definitions selected by route_tables[*].routes. Keys are stable aliases; name optionally overrides the route name.
address_prefix is a CIDR prefix or Azure service tag. next_hop_type accepts VirtualNetworkGateway, VnetLocal, Internet, VirtualAppliance, or None.
next_hop_in_ip_address is required only for VirtualAppliance and must be an IPv4 address. Service-tag availability is checked by Azure at deployment, not by this draft.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.routes : value == null ? false :
      value.address_prefix == null || value.next_hop_type == null ? false :
      trimspace(key) != "" && trimspace(value.address_prefix) != "" &&
      contains(["VirtualNetworkGateway", "VnetLocal", "Internet", "VirtualAppliance", "None"], value.next_hop_type) &&
      (value.next_hop_type == "VirtualAppliance" ? can(cidrnetmask("${value.next_hop_in_ip_address}/32")) : value.next_hop_in_ip_address == "")
    ])
    error_message = "Routes require non-empty keys/prefixes, a supported next-hop type, and an IPv4 next hop only for VirtualAppliance."
  }
}
