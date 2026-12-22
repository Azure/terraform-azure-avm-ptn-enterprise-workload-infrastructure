module "resource_group_locks" {
  source   = "./modules/resource_lock"
  for_each = local.resource_group_locks_to_create

  kind                = each.value.kind
  name                = local.resource_group_lock_module_arguments[each.key].name
  parent_id           = each.value.parent_id
  child_resource_ids  = local.resource_group_lock_module_arguments[each.key].child_resource_ids
  ignore_body_changes = var.ignore_body_changes.authorization_locks
  resource_types      = var.resource_types.authorization_locks
  retry               = var.retry
  timeouts            = var.timeouts
}

module "subnet_locks" {
  source   = "./modules/resource_lock"
  for_each = local.subnet_locks_to_create

  kind                = each.value.kind
  name                = local.subnet_lock_module_arguments[each.key].name
  parent_id           = each.value.parent_id
  ignore_body_changes = var.ignore_body_changes.authorization_locks
  resource_types      = var.resource_types.authorization_locks
  retry               = var.retry
  timeouts            = var.timeouts
}
