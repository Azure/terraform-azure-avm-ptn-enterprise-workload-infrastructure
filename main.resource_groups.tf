module "resource_groups" {
  source   = "./modules/resource_group"
  for_each = local.resource_groups_to_create

  location            = each.value.location
  name                = each.value.name
  parent_id           = local.resource_group_module_arguments[each.key].parent_id
  ignore_body_changes = var.ignore_body_changes.resources_resource_groups
  resource_types      = var.resource_types.resources_resource_groups
  retry               = var.retry
  tags                = each.value.tags
  timeouts            = var.timeouts
}
