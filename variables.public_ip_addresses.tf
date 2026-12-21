variable "public_ip_addresses" {
  type = map(object({
    creation_enabled                 = optional(bool, true)
    ddos_protection_mode             = optional(string, "VirtualNetworkInherited")
    ddos_protection_plan_key         = optional(string, "")
    ddos_protection_plan_resource_id = optional(string, "")
    is_existing_resource             = optional(bool, false)
    location                         = optional(string, "")
    lock_key                         = optional(string, "")
    name                             = optional(string, "")
    resource_group_key               = optional(string, "")
    sku                              = optional(string, "Standard")
    tags                             = optional(map(string))
    zones                            = optional(set(string), [])
  }))
  default     = {}
  description = <<DESCRIPTION
Draft public IPs, referenced by load balancers, NAT gateways, and application gateways.
sku defaults to Standard; zones is the requested availability-zone set. Allocation is intended to be static for Standard IPs.
sku accepts Standard or StandardV2. StandardV2 is zone-redundant and currently usable only with StandardV2 NAT gateways, not load balancers or Application Gateway.
ddos_protection_mode accepts Disabled, Enabled, or VirtualNetworkInherited. Enabled without a plan selects IP Protection. Select a created/existing ddos_protection_plans entry through ddos_protection_plan_key, or a direct ddos_protection_plan_resource_id, not both; either requires Enabled.
StandardV2 DDoS protection is subject to Azure's regional/preview availability; validation does not establish regional availability.
- creation_enabled defaults true and combines with enabled_resources.public_ip_addresses for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent from resource_groups in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
- location falls back to the root location; tags replaces root tags when supplied. These settings apply only to creation.
Existing references do not import resources or grant property, child-resource, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for value in var.public_ip_addresses : value == null ? false :
      value.ddos_protection_plan_key == "" ? true :
      value.ddos_protection_plan_resource_id == "" && value.ddos_protection_mode == "Enabled" &&
      lookup(var.ddos_protection_plans, value.ddos_protection_plan_key, null) != null &&
      (value.is_existing_resource || !value.creation_enabled || !lookup(var.enabled_resources, "public_ip_addresses", false) ||
      contains(local.available_ddos_protection_plan_keys, value.ddos_protection_plan_key))
    ])
    error_message = "Public IP DDoS plan keys must be available, require Enabled, and cannot be combined with a direct plan ID."
  }

  validation {
    condition = alltrue([
      for value in var.public_ip_addresses : value == null ? false :
      contains(["Standard", "StandardV2"], value.sku) &&
      contains(["Disabled", "Enabled", "VirtualNetworkInherited"], value.ddos_protection_mode) &&
      (value.ddos_protection_plan_resource_id == "" ? true :
      value.ddos_protection_mode == "Enabled" && can(provider::azapi::parse_resource_id("Microsoft.Network/ddosProtectionPlans", value.ddos_protection_plan_resource_id))) &&
      (value.sku != "StandardV2" || length(value.zones) == 0 || value.zones == toset(["1", "2", "3"]))
    ])
    error_message = "Public IPs require Standard or StandardV2, a valid DDoS mode, Enabled for an explicit DDoS plan, and zone-redundant zones for StandardV2."
  }

  validation {
    condition     = alltrue([for key, value in var.public_ip_addresses : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "Public IP entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.public_ip_addresses : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "public_ip_addresses", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "Public IPs selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.public_ip_addresses : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
