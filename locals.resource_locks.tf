locals {
  # Descendant dependencies belong to locks, never to RG primary creation.
  resource_group_lock_module_arguments = {
    for key, value in local.resource_group_locks_to_create : key => {
      name = "lock-${value.kind}"
      child_resource_ids = concat(
        value.child_resource_ids,
        [for subnet_key, subnet in local.subnet_locks_to_create : module.subnet_locks[subnet_key].resource_id if subnet.resource_group_key == key]
      )
    }
  }
  subnet_lock_module_arguments = {
    for key, value in local.subnet_locks_to_create : key => {
      name = "lock-${value.kind}"
    }
  }
}

locals {
  resource_group_locks_to_create = {
    for key, value in local.resource_groups_to_create : key => {
      kind      = var.resource_locks[var.resource_groups[key].lock_key].kind
      parent_id = module.resource_groups[key].resource_id
      child_resource_ids = concat(
        [for vnet_key, vnet in local.virtual_networks_to_create : module.virtual_networks[vnet_key].resource_id if vnet.resource_group_key == key],
        [for subnet_key, subnet in local.subnets_to_create : module.virtual_networks[subnet.virtual_network_key].subnets[subnet_key].resource_id if try(local.normalized_virtual_networks[subnet.virtual_network_key].resource_group_key, null) == key]
      )
    } if try(var.resource_locks[var.resource_groups[key].lock_key].enabled, false)
  }
  subnet_locks_to_create = {
    for key, value in local.subnets_to_create : key => {
      kind               = var.resource_locks[var.subnets[key].lock_key].kind
      parent_id          = module.virtual_networks[value.virtual_network_key].subnets[key].resource_id
      resource_group_key = try(local.normalized_virtual_networks[value.virtual_network_key].resource_group_key, null)
    } if try(var.resource_locks[var.subnets[key].lock_key].enabled, false)
  }
}
