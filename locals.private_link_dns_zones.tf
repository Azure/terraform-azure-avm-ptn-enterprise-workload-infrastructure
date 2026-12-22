locals {
  available_private_link_dns_zone_keys = toset([
    for key, value in var.private_link_dns_zones : key if value == null ? false :
    value.is_existing_resource || (value.creation_enabled && lookup(var.enabled_resources, "private_link_dns_zones", false))
  ])
}
