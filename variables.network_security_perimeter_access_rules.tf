variable "network_security_perimeter_access_rules" {
  type = map(object({
    direction                    = string
    address_prefixes             = optional(set(string), [])
    fully_qualified_domain_names = optional(set(string), [])
    subscription_keys            = optional(set(string), [])
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable NSP access-rule descriptors. Profiles select access_rule_keys; each rule is materialized by its profile owner.
direction is Inbound or Outbound. Inbound selects either address_prefixes (CIDRs) or subscription_keys from subscriptions; Outbound selects fully_qualified_domain_names.
Exactly one selector category is required. Subscription GUIDs are translated to subscription ARM IDs by the future adapter.
Unsupported email, phone-number, and service-tag rule types are deliberately not exposed. Private Link traffic is separate from NSP public-access rules.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.network_security_perimeter_access_rules : value == null ? false : value.direction == null ? false :
      can(regex("^[A-Za-z0-9]([A-Za-z0-9_.-]*[A-Za-z0-9_])?$", key)) && length(key) <= 80 &&
      length([for selected in [length(value.address_prefixes) > 0, length(value.subscription_keys) > 0, length(value.fully_qualified_domain_names) > 0] : selected if selected]) == 1 &&
      (value.direction == "Inbound" ? length(value.fully_qualified_domain_names) == 0 :
      value.direction == "Outbound" && length(value.address_prefixes) == 0 && length(value.subscription_keys) == 0) &&
      alltrue([for prefix in value.address_prefixes : can(cidrhost(prefix, 0))]) &&
      alltrue([for subscription in value.subscription_keys : subscription == null ? false : lookup(var.subscriptions, subscription, null) != null]) &&
      alltrue([for domain in value.fully_qualified_domain_names : can(regex("^(\\*\\.)?[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)+$", domain))])
    ])
    error_message = "NSP rules require valid names, Inbound CIDRs or subscription keys, or Outbound FQDNs; select exactly one rule category."
  }
}
