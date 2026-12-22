module "virtual_networks" {
  source   = "Azure/avm-res-network-virtualnetwork/azurerm"
  version  = "0.23.0"
  for_each = local.virtual_networks_to_create

  location             = each.value.location
  parent_id            = local.virtual_network_module_arguments[each.key].parent_id
  address_space        = local.virtual_network_module_arguments[each.key].address_space
  ddos_protection_plan = local.virtual_network_module_arguments[each.key].ddos_protection_plan
  dns_servers          = local.virtual_network_module_arguments[each.key].dns_servers
  enable_telemetry     = var.enable_telemetry
  ignore_body_changes  = var.ignore_body_changes.network_virtual_networks
  ipam_pools           = local.virtual_network_module_arguments[each.key].ipam_pools
  lock                 = local.virtual_network_module_arguments[each.key].lock
  name                 = each.value.name
  retry                = var.retry
  subnets              = local.virtual_network_module_arguments[each.key].subnets
  tags                 = each.value.tags
  timeouts             = var.timeouts
}
