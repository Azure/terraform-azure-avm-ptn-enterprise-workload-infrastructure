locals {
  resource_group_module_arguments = {
    for key, value in local.resource_groups_to_create : key => {
      parent_id = try(local.resolved_subscriptions[value.subscription_key].planned_resource_id, null)
    }
  }
}

locals {
  normalized_resource_groups = {
    for key, value in var.resource_groups : key => {
      mode = value.is_existing_resource ? "existing" : value.creation_enabled && lookup(var.enabled_resources, "resource_groups", false) == true ? "managed" : "disabled"
      name = value.name != "" ? value.name : value.is_existing_resource || !value.creation_enabled || lookup(var.enabled_resources, "resource_groups", false) != true ? null : join("", [
        for part in regexall("\\{[^{}]*\\}|[^{}]+|[{}]", var.naming_conventions.resource_groups) :
        part == "{resource_key}" ? key :
        startswith(part, "{") && endswith(part, "}") ? lookup(var.naming_context, substr(part, 1, length(part) - 2), part) : part
      ])
      subscription_key = value.subscription_key
      location         = value.is_existing_resource ? null : value.location != "" ? value.location : var.location
      tags             = value.is_existing_resource ? null : value.tags != null ? value.tags : var.tags
    } if value != null
  }
  resource_groups_to_create = {
    for key, value in local.normalized_resource_groups : key => value if value.mode == "managed"
  }
  resolved_resource_groups = {
    for key, value in local.normalized_resource_groups : key => merge(value, {
      create            = contains(keys(local.resource_groups_to_create), key)
      available         = value.mode != "disabled"
      subscription_id   = try(local.resolved_subscriptions[value.subscription_key].subscription_id, null)
      parent_id         = try(local.resolved_subscriptions[value.subscription_key].planned_resource_id, null)
      planned_parent_id = try(local.resolved_subscriptions[value.subscription_key].planned_resource_id, null)
      planned_resource_id = value.mode == "disabled" || value.name == null || lookup(local.resolved_subscriptions, value.subscription_key, null) == null ? null : try(
        provider::azapi::subscription_resource_id(local.resolved_subscriptions[value.subscription_key].subscription_id, "Microsoft.Resources/resourceGroups", [value.name]),
        null
      )
      resource_id = value.mode == "managed" ? module.resource_groups[key].resource_id : value.mode == "existing" ? try(
        provider::azapi::subscription_resource_id(local.resolved_subscriptions[value.subscription_key].subscription_id, "Microsoft.Resources/resourceGroups", [value.name]),
        null
      ) : null
    })
  }
}
