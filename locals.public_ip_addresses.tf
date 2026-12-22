locals {
  public_ip_identities = {
    for key, value in var.public_ip_addresses : key => value == null ? key : (
      value.name == "" || lookup(var.resource_groups, value.resource_group_key, null) == null ? key : (
        var.resource_groups[value.resource_group_key].name == "" ||
        lookup(var.subscriptions, var.resource_groups[value.resource_group_key].subscription_key, null) == null ? key :
        lower("${var.subscriptions[var.resource_groups[value.resource_group_key].subscription_key]}/${var.resource_groups[value.resource_group_key].name}/${value.name}")
      )
    )
  }
}
