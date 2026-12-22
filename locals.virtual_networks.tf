locals {
  # Shape inputs from pre-owner maps; resolved VNets include this module's outputs.
  virtual_network_module_arguments = {
    for vnet_key, vnet in local.virtual_networks_to_create : vnet_key => {
      parent_id     = try(local.resolved_resource_groups[vnet.resource_group_key].resource_id, null)
      address_space = length(var.virtual_networks[vnet_key].ipam_pool_prefix_allocations) > 0 ? null : var.virtual_networks[vnet_key].address_space
      ddos_protection_plan = var.virtual_networks[vnet_key].ddos_protection_plan_resource_id != "" || var.virtual_networks[vnet_key].ddos_protection_plan_key != "" ? {
        id     = var.virtual_networks[vnet_key].ddos_protection_plan_resource_id != "" ? var.virtual_networks[vnet_key].ddos_protection_plan_resource_id : lookup(local.existing_ddos_protection_plan_ids, var.virtual_networks[vnet_key].ddos_protection_plan_key, null)
        enable = true
      } : null
      dns_servers = length(var.virtual_networks[vnet_key].dns_servers) > 0 ? { dns_servers = sort(tolist(var.virtual_networks[vnet_key].dns_servers)) } : null
      ipam_pools = length(var.virtual_networks[vnet_key].ipam_pool_prefix_allocations) == 0 ? null : [
        for allocation in var.virtual_networks[vnet_key].ipam_pool_prefix_allocations : {
          id                     = allocation.pool_resource_id
          number_of_ip_addresses = tostring(allocation.number_of_ip_addresses)
        }
      ]
      lock = try(var.resource_locks[var.virtual_networks[vnet_key].lock_key].enabled, false) ? { kind = var.resource_locks[var.virtual_networks[vnet_key].lock_key].kind } : null
      subnets = {
        for key, value in local.subnets_to_create : key => {
          name                              = value.name
          address_prefixes                  = sort(tolist(var.subnets[key].address_prefixes))
          private_endpoint_network_policies = var.subnets[key].private_endpoint_network_policies
          service_endpoints                 = var.subnets[key].service_endpoints
          nat_gateway                       = var.subnets[key].nat_gateway_key == "" ? null : { id = lookup(local.existing_subnet_association_ids.nat_gateways, var.subnets[key].nat_gateway_key, null) }
          network_security_group            = var.subnets[key].network_security_group_key == "" ? null : { id = lookup(local.existing_subnet_association_ids.network_security_groups, var.subnets[key].network_security_group_key, null) }
          route_table                       = var.subnets[key].route_table_key == "" ? null : { id = lookup(local.existing_subnet_association_ids.route_tables, var.subnets[key].route_table_key, null) }
          delegations = [
            for delegation_key, delegation in var.subnets[key].delegations : {
              name               = delegation_key
              service_delegation = { name = delegation.service_name }
            }
          ]
          retry    = var.retry
          timeouts = var.timeouts
        } if value.virtual_network_key == vnet_key
      }
    }
  }
}

locals {
  normalized_virtual_networks = {
    for key, value in var.virtual_networks : key => {
      mode = value.is_existing_resource ? "existing" : value.creation_enabled && lookup(var.enabled_resources, "virtual_networks", false) == true ? "managed" : "disabled"
      name = value.name != "" ? value.name : value.is_existing_resource || !value.creation_enabled || lookup(var.enabled_resources, "virtual_networks", false) != true ? null : join("", [
        for part in regexall("\\{[^{}]*\\}|[^{}]+|[{}]", var.naming_conventions.virtual_networks) :
        part == "{resource_key}" ? key :
        startswith(part, "{") && endswith(part, "}") ? lookup(var.naming_context, substr(part, 1, length(part) - 2), part) : part
      ])
      resource_group_key = value.resource_group_key
      location           = value.is_existing_resource ? null : value.location != "" ? value.location : var.location
      tags               = value.is_existing_resource ? null : value.tags != null ? value.tags : var.tags
    } if value != null
  }
  virtual_networks_to_create = {
    for key, value in local.normalized_virtual_networks : key => value if value.mode == "managed"
  }
  resolved_virtual_networks = {
    for key, value in local.normalized_virtual_networks : key => merge(value, {
      create            = contains(keys(local.virtual_networks_to_create), key)
      available         = value.mode != "disabled"
      subscription_key  = try(local.resolved_resource_groups[value.resource_group_key].subscription_key, null)
      subscription_id   = try(local.resolved_resource_groups[value.resource_group_key].subscription_id, null)
      planned_parent_id = try(local.resolved_resource_groups[value.resource_group_key].planned_resource_id, null)
      planned_resource_id = value.mode == "disabled" || value.name == null || try(local.resolved_resource_groups[value.resource_group_key].planned_resource_id, null) == null ? null : try(
        provider::azapi::build_resource_id(local.resolved_resource_groups[value.resource_group_key].planned_resource_id, "Microsoft.Network/virtualNetworks", value.name),
        null
      )
      parent_id = try(local.resolved_resource_groups[value.resource_group_key].resource_id, null)
      resource_id = value.mode == "managed" ? module.virtual_networks[key].resource_id : value.mode == "existing" ? try(
        provider::azapi::build_resource_id(local.resolved_resource_groups[value.resource_group_key].resource_id, "Microsoft.Network/virtualNetworks", value.name),
        null
      ) : null
    })
  }
  virtual_network_identities = {
    for key, value in var.virtual_networks : key => value == null ? key : (
      value.name == "" || lookup(var.resource_groups, value.resource_group_key, null) == null ? key :
      var.resource_groups[value.resource_group_key].name == "" ||
      lookup(var.subscriptions, var.resource_groups[value.resource_group_key].subscription_key, null) == null ? key :
      lower("${var.subscriptions[var.resource_groups[value.resource_group_key].subscription_key]}/${var.resource_groups[value.resource_group_key].name}/${value.name}")
    )
  }
}
