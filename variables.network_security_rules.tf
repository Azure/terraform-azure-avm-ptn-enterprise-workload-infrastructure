variable "network_address_spaces" {
  type        = map(string)
  default     = {}
  description = "Draft aliases for individual IP addresses, CIDR prefixes, or Azure service tags used by network security rule address_space selectors."
  nullable    = false
}

variable "network_ports" {
  type        = map(string)
  default     = {}
  description = "Draft port aliases used by network security rules, for example https = \"443\" or ephemeral = \"49152-65535\"."
  nullable    = false
}

variable "network_security_rules" {
  type = map(object({
    allow = optional(object({
      in = optional(object({
        from = optional(object({
          address_space = optional(string)
          network       = optional(object({ name = string }))
          port_names    = optional(set(string), [])
          subnet        = optional(object({ network_name = string, subnet_name = string }))
          vm_set        = optional(object({ name = string }))
        }))
        to = optional(object({
          address_space = optional(string)
          network       = optional(object({ name = string }))
          subnet        = optional(object({ network_name = string, subnet_name = string }))
          vm_set        = optional(object({ name = string }))
        }))
      }))
      out = optional(object({
        from = optional(object({
          address_space = optional(string)
          network       = optional(object({ name = string }))
          port_names    = optional(set(string), [])
          subnet        = optional(object({ network_name = string, subnet_name = string }))
          vm_set        = optional(object({ name = string }))
        }))
        to = optional(object({
          address_space = optional(string)
          network       = optional(object({ name = string }))
          subnet        = optional(object({ network_name = string, subnet_name = string }))
          vm_set        = optional(object({ name = string }))
        }))
      }))
    }), {})
    deny = optional(object({
      in = optional(object({
        from = optional(object({
          address_space = optional(string)
          network       = optional(object({ name = string }))
          port_names    = optional(set(string), [])
          subnet        = optional(object({ network_name = string, subnet_name = string }))
          vm_set        = optional(object({ name = string }))
        }))
        to = optional(object({
          address_space = optional(string)
          network       = optional(object({ name = string }))
          subnet        = optional(object({ network_name = string, subnet_name = string }))
          vm_set        = optional(object({ name = string }))
        }))
      }))
      out = optional(object({
        from = optional(object({
          address_space = optional(string)
          network       = optional(object({ name = string }))
          port_names    = optional(set(string), [])
          subnet        = optional(object({ network_name = string, subnet_name = string }))
          vm_set        = optional(object({ name = string }))
        }))
        to = optional(object({
          address_space = optional(string)
          network       = optional(object({ name = string }))
          subnet        = optional(object({ network_name = string, subnet_name = string }))
          vm_set        = optional(object({ name = string }))
        }))
      }))
    }), {})
    port_names = optional(set(string), [])
    priority   = number
    protocol   = optional(string, "*")
  }))
  default     = {}
  description = <<DESCRIPTION
Draft reusable AzRI-style traffic rules, keyed by aliases referenced in each NSG's security_rules set.
- priority is an explicit integer from 100 to 4096. Priorities must be unique within each NSG and direction; set ordering has no significance.
- Define exactly one of allow.in, allow.out, deny.in, or deny.out per alias. Its from and to blocks describe source and destination, respectively, regardless of direction.
- Each endpoint selects at most one address source: address_space selects network_address_spaces; network.name selects a virtual_networks key; subnet.network_name and subnet.subnet_name select the parent VNet key and the subnet key.
- vm_set.name uses the legacy selector spelling and refers to the application_security_groups key for a server group, not a VMSS name or ARM ID. The servers join that group through their NIC IP configuration's application_security_group_keys.
- protocol defaults to "*". Rule-level port_names selects destination port aliases; from.port_names selects source port aliases. Omitted port lists match any port; an endpoint with no address selector matches any address.
Subnet selectors used by active managed NSGs resolve address_prefixes from configured CIDRs for managed subnets and an AzAPI read for existing subnets. Existing reads normalize Azure addressPrefix/addressPrefixes and require read permission and a subnet that already exists at the input-derived scope. Unused rules and disabled NSGs trigger no reads.
Active subnet selectors must select an available subnet and its actual parent VNet key. Other selector expansion and NSG/rule provisioning remain unwired.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for rule in var.network_security_rules : rule == null ? false :
      rule.priority == null ? false : floor(rule.priority) == rule.priority && rule.priority >= 100 && rule.priority <= 4096
    ])
    error_message = "Every network security rule requires an integer priority from 100 to 4096."
  }

  validation {
    condition = alltrue([
      for rule in var.network_security_rules : rule == null ? false : length([
        for branch in [rule.allow.in, rule.allow.out, rule.deny.in, rule.deny.out] : branch if branch != null
      ]) == 1
    ])
    error_message = "Each network security rule must define exactly one of allow.in, allow.out, deny.in, or deny.out."
  }
  validation {
    condition = alltrue(flatten([
      for rule in var.network_security_rules : rule == null ? [] : [
        for port in setunion(rule.port_names, flatten([
          for branch in [rule.allow.in, rule.allow.out, rule.deny.in, rule.deny.out] : branch == null ? [] : (
            branch.from == null ? [] : tolist(branch.from.port_names)
          )
        ])) : port == null ? false : lookup(var.network_ports, port, null) != null
      ]
    ]))
    error_message = "All destination and source port_names must reference defined network_ports aliases."
  }
  validation {
    condition = alltrue(flatten([
      for rule in var.network_security_rules : rule == null ? [] : [
        for branch in [rule.allow.in, rule.allow.out, rule.deny.in, rule.deny.out] : branch == null ? [] : [
          for endpoint in [branch.from, branch.to] : endpoint == null ? true : (
            length([for selected in [endpoint.address_space, endpoint.network, endpoint.subnet, endpoint.vm_set] : true if selected != null]) <= 1 &&
            (endpoint.address_space == null ? true : lookup(var.network_address_spaces, endpoint.address_space, null) != null) &&
            (endpoint.network == null ? true : endpoint.network.name == null ? false : contains(keys(var.virtual_networks), endpoint.network.name)) &&
            (endpoint.subnet == null ? true : (
              endpoint.subnet.network_name != null && endpoint.subnet.subnet_name != null ? (
                contains(keys(var.virtual_networks), endpoint.subnet.network_name) && contains(keys(var.subnets), endpoint.subnet.subnet_name)
              ) : false
            )) &&
            (endpoint.vm_set == null ? true : endpoint.vm_set.name == null ? false : contains(keys(var.application_security_groups), endpoint.vm_set.name))
          )
        ]
      ]
    ]))
    error_message = "Each rule endpoint must select at most one address source and reference existing address-space, VNet, subnet, or server-group keys."
  }
}
