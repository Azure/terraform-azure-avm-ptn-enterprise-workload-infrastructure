output "resolved_subscriptions" {
  value       = local.resolved_subscriptions
  description = "Temporary subscription resolution by alias: normalized subscription_id and calculated planned_resource_id. These are input-derived scopes, not Azure lookups."
}

output "resolved_resource_groups" {
  value       = local.resolved_resource_groups
  description = "Resource-group resolution by input key. resource_id comes from the creation module for managed entries, is constructed for existing references, and is null for disabled entries. planned_* IDs remain input-derived previews; availability is not an Azure existence check."

  precondition {
    condition = alltrue([
      for value in local.resolved_resource_groups : value.mode == "disabled" ? true :
      value.name == null ? false :
      trimspace(value.name) != "" && length(regexall("[{}]", value.name)) == 0 && value.planned_resource_id != null
    ])
    error_message = "Active resource groups must resolve a subscription and non-empty name without unresolved naming tokens; planned resource IDs must be constructible."
  }
}

output "resolved_virtual_networks" {
  value       = local.resolved_virtual_networks
  description = "VNet resolution by input key. parent_id/resource_id use managed module outputs where applicable; existing IDs are constructed without lookups. planned_* IDs remain input-derived previews, independent of deployed outputs."

  precondition {
    condition = alltrue([
      for key, value in local.virtual_networks_to_create :
      var.virtual_networks[key].ddos_protection_plan_key == "" ? true :
      lookup(local.existing_ddos_protection_plan_ids, var.virtual_networks[key].ddos_protection_plan_key, null) != null
    ])
    error_message = "VNet DDoS plan keys must currently select existing plans in available resource groups. Managed DDoS plan provisioning is not wired yet; use an existing plan key or direct resource ID."
  }

  precondition {
    condition = alltrue([
      for value in local.resolved_virtual_networks : value.mode == "disabled" ? true :
      value.name == null ? false :
      trimspace(value.name) != "" && length(regexall("[{}]", value.name)) == 0 && value.planned_resource_id != null
    ])
    error_message = "Active VNets must resolve an available resource group and non-empty name without unresolved naming tokens; a disabled resource group cannot satisfy the parent relationship."
  }
}

output "resolved_subnets" {
  value       = local.resolved_subnets
  description = "Subnet resolution by input key. Managed resource_id values come from the owning VNet AVM; existing IDs are constructed and disabled IDs are null. address_prefixes uses configured managed CIDRs or normalized Azure results for existing subnets referenced by active NSG rules; otherwise it is null. planned_* IDs remain previews."

  precondition {
    condition = alltrue([
      for reference in local.network_security_rule_subnet_references : try(
        local.normalized_subnets[reference.subnet_name].mode != "disabled" &&
        local.normalized_subnets[reference.subnet_name].virtual_network_key == reference.network_name,
        false
      )
    ])
    error_message = "Active NSG rules must reference available subnets and match each subnet's virtual_network_key."
  }

  precondition {
    condition = alltrue([
      for prefixes in local.network_security_rule_subnet_prefixes :
      length(prefixes) > 0 && alltrue([for prefix in prefixes : can(cidrhost(prefix, 0))])
    ])
    error_message = "Subnet selectors in active NSG rules must resolve non-empty valid CIDR address_prefixes; Azure must return addressPrefix or addressPrefixes. No wildcard fallback is permitted."
  }

  precondition {
    condition = alltrue([
      for key, value in local.subnets_to_create :
      (var.subnets[key].nat_gateway_key == "" ? true : lookup(local.existing_subnet_association_ids.nat_gateways, var.subnets[key].nat_gateway_key, null) != null) &&
      (var.subnets[key].network_security_group_key == "" ? true : lookup(local.existing_subnet_association_ids.network_security_groups, var.subnets[key].network_security_group_key, null) != null) &&
      (var.subnets[key].route_table_key == "" ? true : lookup(local.existing_subnet_association_ids.route_tables, var.subnets[key].route_table_key, null) != null)
    ])
    error_message = "Subnet NAT, NSG, and route-table keys must currently select existing resources in available resource groups; their managed owners are not wired yet."
  }

  precondition {
    condition = alltrue(flatten([
      for key, value in local.subnets_to_create : [
        for delegation in var.subnets[key].delegations : delegation == null ? true : length(delegation.actions) == 0
      ]
    ]))
    error_message = "The pinned VNet AVM supports delegation service names but not explicit actions. Leave delegation actions empty; they cannot be silently discarded."
  }

  precondition {
    condition = alltrue([
      for value in local.resolved_subnets : value.mode == "disabled" ? true :
      value.name == null ? false :
      trimspace(value.name) != "" && length(regexall("[{}]", value.name)) == 0 && value.planned_resource_id != null
    ])
    error_message = "Active subnets must resolve an available VNet and non-empty name without unresolved naming tokens; disabled parents cannot satisfy the scope chain."
  }
}
