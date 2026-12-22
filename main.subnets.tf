data "azapi_resource" "existing_subnets" {
  for_each = local.existing_subnets_to_read

  resource_id            = each.value.resource_id
  type                   = var.resource_types.network_virtual_networks_subnets
  response_export_values = ["properties.addressPrefix", "properties.addressPrefixes"]
  retry                  = var.retry

  timeouts {
    read = var.timeouts.read
  }

  lifecycle {
    precondition {
      condition     = can(provider::azapi::parse_resource_id("Microsoft.Network/virtualNetworks/subnets", each.value.resource_id))
      error_message = "Existing subnet lookups require a complete subscription, resource-group, VNet, and subnet identity known from inputs."
    }
  }
}
