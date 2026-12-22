locals {
  active_network_security_rule_keys = toset(flatten([
    for group in var.network_security_groups : group == null ? [] :
    group.is_existing_resource || !group.creation_enabled || !lookup(var.enabled_resources, "network_security_groups", false) ? [] : tolist(group.security_rules)
  ]))
  network_security_rule_subnet_references = flatten([
    for key in local.active_network_security_rule_keys : lookup(var.network_security_rules, key, null) == null ? [] : flatten([
      for branch in [var.network_security_rules[key].allow.in, var.network_security_rules[key].allow.out, var.network_security_rules[key].deny.in, var.network_security_rules[key].deny.out] : branch == null ? [] : [
        for endpoint in [branch.from, branch.to] : endpoint.subnet if endpoint == null ? false : endpoint.subnet != null
      ]
    ])
  ])
  network_security_rule_subnet_keys = toset([
    for reference in local.network_security_rule_subnet_references : reference.subnet_name
  ])
  network_security_rule_subnet_prefixes = merge(
    {
      for key, subnet in local.normalized_subnets : key => sort(tolist(var.subnets[key].address_prefixes))
      if subnet.mode == "managed" && contains(local.network_security_rule_subnet_keys, key)
    },
    local.existing_subnet_address_prefixes
  )
}
