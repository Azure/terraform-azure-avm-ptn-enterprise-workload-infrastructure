locals {
  # Existing lookups use input-only identity, never managed parent outputs.
  existing_subnets_to_read = {
    for key, subnet in local.normalized_subnets : key => {
      resource_id = try(provider::azapi::build_resource_id(
        provider::azapi::build_resource_id(
          provider::azapi::subscription_resource_id(
            local.resolved_subscriptions[local.normalized_resource_groups[local.normalized_virtual_networks[subnet.virtual_network_key].resource_group_key].subscription_key].subscription_id,
            "Microsoft.Resources/resourceGroups",
            [local.normalized_resource_groups[local.normalized_virtual_networks[subnet.virtual_network_key].resource_group_key].name]
          ),
          "Microsoft.Network/virtualNetworks",
          local.normalized_virtual_networks[subnet.virtual_network_key].name
        ),
        "Microsoft.Network/virtualNetworks/subnets",
        subnet.name
      ), null)
    } if subnet.mode == "existing" && contains(local.network_security_rule_subnet_keys, key)
  }
  existing_subnet_address_prefixes = {
    for key, subnet in data.azapi_resource.existing_subnets : key => sort(distinct(compact(concat(
      try(subnet.output.properties.addressPrefixes, null) == null ? [] : tolist(subnet.output.properties.addressPrefixes),
      try(subnet.output.properties.addressPrefix, null) == null ? [] : [subnet.output.properties.addressPrefix]
    ))))
  }
  existing_subnet_association_ids = {
    for family, catalog in {
      nat_gateways            = { resource_type = "Microsoft.Network/natGateways", entries = var.nat_gateways }
      network_security_groups = { resource_type = "Microsoft.Network/networkSecurityGroups", entries = var.network_security_groups }
      route_tables            = { resource_type = "Microsoft.Network/routeTables", entries = var.route_tables }
      } : family => {
      for key, value in catalog.entries : key => try(
        provider::azapi::build_resource_id(local.resolved_resource_groups[value.resource_group_key].resource_id, catalog.resource_type, value.name),
        null
      ) if value == null ? false : value.is_existing_resource
    }
  }
  normalized_subnets = {
    for key, value in var.subnets : key => {
      mode = value.is_existing_resource ? "existing" : value.creation_enabled && lookup(var.enabled_resources, "subnets", false) == true ? "managed" : "disabled"
      name = value.name != "" ? value.name : value.is_existing_resource || !value.creation_enabled || lookup(var.enabled_resources, "subnets", false) != true ? null : join("", [
        for part in regexall("\\{[^{}]*\\}|[^{}]+|[{}]", var.naming_conventions.subnets) :
        part == "{resource_key}" ? key :
        startswith(part, "{") && endswith(part, "}") ? lookup(var.naming_context, substr(part, 1, length(part) - 2), part) : part
      ])
      virtual_network_key = value.virtual_network_key
    } if value != null
  }
  subnets_to_create = {
    for key, value in local.normalized_subnets : key => value if value.mode == "managed"
  }
  resolved_subnets = {
    for key, value in local.normalized_subnets : key => merge(value, {
      create             = contains(keys(local.subnets_to_create), key)
      available          = value.mode != "disabled"
      resource_group_key = try(local.resolved_virtual_networks[value.virtual_network_key].resource_group_key, null)
      subscription_key   = try(local.resolved_virtual_networks[value.virtual_network_key].subscription_key, null)
      subscription_id    = try(local.resolved_virtual_networks[value.virtual_network_key].subscription_id, null)
      address_prefixes   = value.mode == "managed" ? sort(tolist(var.subnets[key].address_prefixes)) : lookup(local.existing_subnet_address_prefixes, key, null)
      planned_parent_id  = try(local.resolved_virtual_networks[value.virtual_network_key].planned_resource_id, null)
      planned_resource_id = value.mode == "disabled" || value.name == null || try(local.resolved_virtual_networks[value.virtual_network_key].planned_resource_id, null) == null ? null : try(
        provider::azapi::build_resource_id(local.resolved_virtual_networks[value.virtual_network_key].planned_resource_id, "Microsoft.Network/virtualNetworks/subnets", value.name),
        null
      )
      parent_id = try(local.resolved_virtual_networks[value.virtual_network_key].resource_id, null)
      resource_id = value.mode == "managed" ? module.virtual_networks[value.virtual_network_key].subnets[key].resource_id : value.mode == "existing" ? try(
        provider::azapi::build_resource_id(local.resolved_virtual_networks[value.virtual_network_key].resource_id, "Microsoft.Network/virtualNetworks/subnets", value.name),
        null
      ) : null
    })
  }
}
