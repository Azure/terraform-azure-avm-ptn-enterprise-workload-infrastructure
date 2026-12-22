locals {
  existing_ddos_protection_plan_ids = {
    for key, value in var.ddos_protection_plans : key => try(
      provider::azapi::build_resource_id(local.resolved_resource_groups[value.resource_group_key].resource_id, "Microsoft.Network/ddosProtectionPlans", value.name),
      null
    ) if value == null ? false : value.is_existing_resource
  }
  available_ddos_protection_plan_keys = toset([
    for key, value in var.ddos_protection_plans : key if value == null ? false :
    value.is_existing_resource || (value.creation_enabled && lookup(var.enabled_resources, "ddos_protection_plans", false))
  ])
}
