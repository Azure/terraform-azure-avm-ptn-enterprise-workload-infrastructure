variable "nat_gateways" {
  type = map(object({
    creation_enabled        = optional(bool, true)
    idle_timeout_in_minutes = optional(number, 4)
    is_existing_resource    = optional(bool, false)
    location                = optional(string, "")
    lock_key                = optional(string, "")
    name                    = optional(string, "")
    public_ip_address_keys  = optional(set(string), [])
    resource_group_key      = optional(string, "")
    sku                     = optional(string, "Standard")
    tags                    = optional(map(string))
    zones                   = optional(set(string), [])
  }))
  default     = {}
  description = <<DESCRIPTION
Draft NAT gateways. public_ip_address_keys selects public_ip_addresses; subnets select NAT gateways through nat_gateway_key.
idle_timeout_in_minutes defaults to 4; zones selects availability zones.
sku accepts Standard or StandardV2 and must match every referenced public IP's SKU. StandardV2 is zone-redundant; omit zones or supply all three zones. Regional support must be verified before deployment.
- creation_enabled defaults true and combines with enabled_resources.nat_gateways for creation.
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
      for value in var.nat_gateways : value == null ? false :
      contains(["Standard", "StandardV2"], value.sku) &&
      floor(value.idle_timeout_in_minutes) == value.idle_timeout_in_minutes && value.idle_timeout_in_minutes >= 4 && value.idle_timeout_in_minutes <= 120 &&
      (value.sku != "StandardV2" || length(value.zones) == 0 || value.zones == toset(["1", "2", "3"])) &&
      alltrue([for key in value.public_ip_address_keys : key == null ? false :
        lookup(var.public_ip_addresses, key, null) == null ? false : var.public_ip_addresses[key].sku == value.sku &&
        (value.is_existing_resource || !value.creation_enabled || !lookup(var.enabled_resources, "nat_gateways", false) ||
          var.public_ip_addresses[key].is_existing_resource ||
      (var.public_ip_addresses[key].creation_enabled && lookup(var.enabled_resources, "public_ip_addresses", false)))])
    ])
    error_message = "NAT gateways require a supported SKU, an integer idle timeout of 4-120 minutes, zone redundancy for StandardV2, and public IP keys with matching SKUs."
  }

  validation {
    condition     = alltrue([for key, value in var.nat_gateways : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "NAT gateway entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.nat_gateways : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "nat_gateways", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "NAT gateways selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.nat_gateways : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
