variable "application_gateways" {
  type = map(object({
    backend_pools = optional(map(object({
      fqdns           = optional(set(string), [])
      ip_addresses    = optional(set(string), [])
      membership_mode = optional(string, "Nic")
    })), {})
    certificates = optional(map(object({
      key_vault_secret_id = string
    })), {})
    creation_enabled = optional(bool, true)
    hosted_sites = optional(map(object({
      backend_pool_key     = string
      certificate_key      = string
      custom_domain        = string
      priority             = number
      public_priority      = optional(number)
      backend_port         = optional(number, 443)
      backend_protocol     = optional(string, "Https")
      cookie_affinity      = optional(bool, false)
      enabled              = optional(bool, true)
      health_probe_key     = optional(string, "")
      ingress_mode         = optional(string, "private")
      private_listener_key = optional(string, "private")
      public_listener_key  = optional(string, "public")
      request_timeout      = optional(number, 30)
      waf_policy_key       = optional(string, "")
    })), {})
    is_existing_resource = optional(bool, false)
    listeners = optional(map(object({
      ingress_mode = string
      port         = optional(number, 443)
      protocol     = optional(string, "Https")
    })), {})
    location              = optional(string, "")
    managed_identity_key  = optional(string, "")
    lock_key              = optional(string, "")
    name                  = optional(string, "")
    private_ip_address    = optional(string, "")
    public_ip_address_key = optional(string, "")
    resource_group_key    = optional(string, "")
    sku                   = optional(string, "WAF_v2")
    subnet_key            = optional(string, "")
    tags                  = optional(map(string))
    waf_policy_key        = optional(string, "")
    zones                 = optional(set(string), [])
  }))
  default     = {}
  description = <<DESCRIPTION
Draft Application Gateways with a hosted-site abstraction, not an APIM deployment.
Common resource fields apply. subnet_key, public_ip_address_key, and managed_identity_key select their resource catalogs.
- sku defaults to WAF_v2; zones selects availability zones; waf_policy_key selects a gateway-wide WAF policy.
- certificates maps aliases to Key Vault HTTPS secret URIs (key_vault_secret_id), not ARM IDs or certificate contents.
- backend_pools selects Nic or Address membership. Nic pools have no inline members; Address pools accept separate ip_addresses and fqdns.
- hosted_sites is keyed by site alias. Enabled sites reference a backend_pool_key, certificate_key, custom_domain, and explicit stable priority.
  backend_protocol/port, health_probe_key, cookie_affinity, and request_timeout describe generated backend settings and reusable probes.
  waf_policy_key optionally selects a per-site policy. The intended expansion includes HTTPS listeners, HTTP redirects, and routing rules.
Pool existence must not depend on member count. NIC membership is supplied through VM/VMSS NIC owners, never a competing gateway-side NIC patch.
listeners maps aliases to private/public ingress_mode, port, and protocol; hosted sites default to private and select private_listener_key/public_listener_key as required by ingress_mode (private, public, both).
Active sites require matching listener entries. Public listeners require a usable Standard public IP key; private listeners require a valid private_ip_address and a known subnet_key.
For ingress_mode=both, priority is the private routing-rule priority and public_priority is required for the separate public rule. Enabled routing-rule priorities must be unique integers from 1 to 20000.
health_probe_key selects a reusable Http/Https probe; Tcp probes are not valid for Application Gateway.
Public IP ownership is exclusive across active NAT gateways, load-balancer frontends, and Application Gateways. Multiple sites/listeners on the same gateway may share that gateway's frontend.
- creation_enabled defaults true and combines with enabled_resources.application_gateways for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent from resource_groups in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
- location falls back to the root location; tags replaces root tags when supplied. These settings apply only to creation.
Existing references do not import resources or grant property, child-resource, NIC, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for gateway in var.application_gateways : gateway == null ? false :
      alltrue([for listener in gateway.listeners : listener == null ? false :
        contains(["private", "public"], listener.ingress_mode) && contains(["Http", "Https"], listener.protocol) &&
      floor(listener.port) == listener.port && listener.port >= 1 && listener.port <= 65535]) &&
      alltrue([for site in gateway.hosted_sites : site == null ? false :
        contains(["private", "public", "both"], site.ingress_mode) &&
        (site.priority == null ? false : floor(site.priority) == site.priority && site.priority >= 1 && site.priority <= 20000) &&
        (site.ingress_mode == "both" ? (site.public_priority == null ? false :
        floor(site.public_priority) == site.public_priority && site.public_priority >= 1 && site.public_priority <= 20000) : site.public_priority == null) &&
        (site.health_probe_key == "" ? true : lookup(var.health_probes, site.health_probe_key, null) == null ? false :
      contains(["Http", "Https"], var.health_probes[site.health_probe_key].protocol))])
    ])
    error_message = "Gateway listeners/sites require valid ingress modes, protocols/ports, and Http/Https health-probe keys."
  }
  validation {
    condition = alltrue(flatten([
      for gateway in var.application_gateways : gateway == null ? [false] :
      gateway.is_existing_resource || !gateway.creation_enabled || !lookup(var.enabled_resources, "application_gateways", false) ? [] : [
        for site in gateway.hosted_sites : site == null ? false : !site.enabled ? true : (
          (site.ingress_mode == "public" || site.ingress_mode == "both" ? (
            lookup(gateway.listeners, site.public_listener_key, null) == null ? false :
            gateway.listeners[site.public_listener_key].ingress_mode == "public" &&
            (lookup(var.public_ip_addresses, gateway.public_ip_address_key, null) == null ? false :
              var.public_ip_addresses[gateway.public_ip_address_key].sku == "Standard" &&
              (var.public_ip_addresses[gateway.public_ip_address_key].is_existing_resource ||
            (var.public_ip_addresses[gateway.public_ip_address_key].creation_enabled && lookup(var.enabled_resources, "public_ip_addresses", false))))
          ) : true) &&
          (site.ingress_mode == "private" || site.ingress_mode == "both" ? (
            lookup(gateway.listeners, site.private_listener_key, null) == null ? false :
            gateway.listeners[site.private_listener_key].ingress_mode == "private" &&
            can(cidrnetmask("${gateway.private_ip_address}/32")) && lookup(var.subnets, gateway.subnet_key, null) != null
          ) : true)
        )
      ]
    ]))
    error_message = "Active hosted sites require matching private/public listeners and corresponding usable frontend configuration for their ingress_mode."
  }
  # Keep the cross-service ownership check at the downstream end of the variable dependency graph.
  validation {
    condition = (alltrue([
      for identity in values(local.public_ip_identities) : length(concat(
        [for gateway in var.application_gateways : gateway if gateway == null ? false :
          (gateway.is_existing_resource || (gateway.creation_enabled && lookup(var.enabled_resources, "application_gateways", false))) &&
        gateway.public_ip_address_key != "" && lookup(local.public_ip_identities, gateway.public_ip_address_key, "") == identity],
        flatten([for balancer in var.load_balancers : balancer == null ? [] :
          !balancer.is_existing_resource && (!balancer.creation_enabled || !lookup(var.enabled_resources, "load_balancers", false)) ? [] : [
            for frontend in balancer.frontend_ip_configurations : frontend if frontend == null ? false :
            frontend.public_ip_address_key != "" && lookup(local.public_ip_identities, frontend.public_ip_address_key, "") == identity
        ]]),
        flatten([for gateway in var.nat_gateways : gateway == null ? [] :
          !gateway.is_existing_resource && (!gateway.creation_enabled || !lookup(var.enabled_resources, "nat_gateways", false)) ? [] : [
            for ip in gateway.public_ip_address_keys : ip if ip == null ? false : lookup(local.public_ip_identities, ip, "") == identity
        ]])
      )) <= 1
      ]) &&
      alltrue([for gateway in var.application_gateways : gateway == null ? false :
        gateway.public_ip_address_key == "" ? true :
        lookup(var.public_ip_addresses, gateway.public_ip_address_key, null) == null ? false :
    var.public_ip_addresses[gateway.public_ip_address_key].sku == "Standard"]))
    error_message = "A public IP cannot be reused by different active services/frontends; Application Gateway public IPs must use Standard, not StandardV2."
  }

  validation {
    condition     = alltrue([for key, value in var.application_gateways : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Application Gateway entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.application_gateways : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "application_gateways", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Application Gateways selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }
  validation {
    condition = alltrue(flatten([
      for value in var.application_gateways : value == null ? [false] : [
        for pool in value.backend_pools : pool == null ? false : (
          contains(["Nic", "Address"], pool.membership_mode) &&
          (pool.membership_mode != "Nic" || (length(pool.ip_addresses) == 0 && length(pool.fqdns) == 0)) &&
          alltrue([for ip in pool.ip_addresses : can(cidrnetmask("${ip}/32"))])
        )
      ]
    ]))
    error_message = "Gateway pools must select Nic or Address membership; Nic pools cannot declare addresses, and IP members must be IPv4 addresses."
  }
  validation {
    condition = alltrue([
      for value in var.application_gateways : value == null ? false : (
        length(flatten([for site in value.hosted_sites : site.ingress_mode == "both" ? [site.priority, site.public_priority] : [site.priority] if site == null ? false : site.enabled])) ==
        length(distinct(flatten([for site in value.hosted_sites : site.ingress_mode == "both" ? [site.priority, site.public_priority] : [site.priority] if site == null ? false : site.enabled])))
      )
    ])
    error_message = "Enabled hosted sites within a gateway must have unique routing priorities."
  }

  validation {
    condition = alltrue([
      for value in var.application_gateways : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }

  validation {
    condition = alltrue([
      for value in var.application_gateways : value == null ? false :
      !value.is_existing_resource || (length(value.backend_pools) == 0 && length(value.certificates) == 0 && length(value.hosted_sites) == 0 && length(value.listeners) == 0)
    ])
    error_message = "Unmanaged application_gateways cannot request owned child-resource creation or updates."
  }
}
