locals {
  associable_network_security_perimeter_profile_keys = toset([
    for key, value in var.network_security_perimeter_profiles : key if value == null ? false :
    lookup(var.network_security_perimeters, value.network_security_perimeter_key, null) == null ? false :
    !var.network_security_perimeters[value.network_security_perimeter_key].is_existing_resource &&
    var.network_security_perimeters[value.network_security_perimeter_key].creation_enabled &&
    lookup(var.enabled_resources, "network_security_perimeters", false) &&
    (value.is_existing_resource || (value.creation_enabled && lookup(var.enabled_resources, "network_security_perimeter_profiles", false)))
  ])
}
