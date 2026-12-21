variable "load_balancers" {
  type = map(object({
    backend_pools = optional(map(object({
      membership_mode     = optional(string, "Nic")
      ip_addresses        = optional(set(string), [])
      virtual_network_key = optional(string, "")
    })), {})
    creation_enabled = optional(bool, true)
    frontend_ip_configurations = optional(map(object({
      private_ip_address    = optional(string, "")
      public_ip_address_key = optional(string, "")
      subnet_key            = optional(string, "")
    })), {})
    is_existing_resource = optional(bool, false)
    location             = optional(string, "")
    lock_key             = optional(string, "")
    name                 = optional(string, "")
    resource_group_key   = optional(string, "")
    rules = optional(map(object({
      backend_pool_key              = string
      backend_port                  = number
      frontend_ip_configuration_key = string
      frontend_port                 = number
      protocol                      = string
      health_probe_key              = optional(string, "")
    })), {})
    tags = optional(map(string))
  }))
  default     = {}
  description = <<DESCRIPTION
Draft load balancers. Common resource fields apply.
- frontend_ip_configurations selects a public_ip_address_key or subnet_key with optional private_ip_address.
- backend_pools is keyed by pool alias. membership_mode is Nic (default) or Ip.
  Nic pools remain present with no addresses and receive members only through VM/VMSS NIC IP configurations.
  Ip pools use ip_addresses and virtual_network_key; the same pool must not mix ownership modes.
- rules supplies ports/protocol and references local frontends/pools and an optional reusable health_probe_key from health_probes.
- Public frontends require a Standard public IP; StandardV2 public IPs are reserved for StandardV2 NAT gateways.
This first draft does not expose every LB option or validate all rule references.
- creation_enabled defaults true and combines with enabled_resources.load_balancers for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent from resource_groups in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
- location falls back to the root location; tags replaces root tags when supplied. These settings apply only to creation.
Existing references do not import resources or grant property, child-resource, NIC, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue(flatten([
      for value in var.load_balancers : value == null ? [false] : concat(
        [for frontend in value.frontend_ip_configurations : frontend == null ? false :
          frontend.public_ip_address_key == "" ? true :
          lookup(var.public_ip_addresses, frontend.public_ip_address_key, null) == null ? false :
          var.public_ip_addresses[frontend.public_ip_address_key].sku == "Standard" &&
          (value.is_existing_resource || !value.creation_enabled || !lookup(var.enabled_resources, "load_balancers", false) ||
            var.public_ip_addresses[frontend.public_ip_address_key].is_existing_resource ||
        (var.public_ip_addresses[frontend.public_ip_address_key].creation_enabled && lookup(var.enabled_resources, "public_ip_addresses", false)))],
        [for rule in value.rules : rule == null ? false :
        rule.health_probe_key == "" || lookup(var.health_probes, rule.health_probe_key, null) != null]
      )
    ]))
    error_message = "Load-balancer public frontends require a Standard public IP key; health_probe_key must select a defined health probe."
  }

  validation {
    condition     = alltrue([for key, value in var.load_balancers : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Load balancer entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.load_balancers : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "load_balancers", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Load balancers selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }
  validation {
    condition = alltrue(flatten([
      for value in var.load_balancers : value == null ? [false] : [
        for pool in value.backend_pools : pool == null ? false : (
          contains(["Nic", "Ip"], pool.membership_mode) &&
          (pool.membership_mode != "Nic" || length(pool.ip_addresses) == 0) &&
          alltrue([for ip in pool.ip_addresses : can(cidrnetmask("${ip}/32"))])
        )
      ]
    ]))
    error_message = "LB pools must select Nic or Ip membership; Nic pools cannot declare addresses, and IP members must be IPv4 addresses."
  }

  validation {
    condition = alltrue([
      for value in var.load_balancers : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }

  validation {
    condition = alltrue([
      for value in var.load_balancers : value == null ? false :
      !value.is_existing_resource || (length(value.backend_pools) == 0 && length(value.rules) == 0)
    ])
    error_message = "Unmanaged load_balancers cannot request owned child-resource creation or updates."
  }
}
