variable "web_application_firewall_policies" {
  type = map(object({
    creation_enabled     = optional(bool, true)
    is_existing_resource = optional(bool, false)
    location             = optional(string, "")
    managed_rule_sets = optional(map(object({
      type    = string
      version = string
    })), {})
    mode               = optional(string, "Prevention")
    lock_key           = optional(string, "")
    name               = optional(string, "")
    resource_group_key = optional(string, "")
    tags               = optional(map(string))
  }))
  default     = {}
  description = <<DESCRIPTION
Draft Application Gateway WAF policies, selected by gateway-wide or hosted-site waf_policy_key.
Common resource fields apply. mode selects Detection or Prevention (default).
managed_rule_sets maps aliases to rule-set type and version.
Custom rules, exclusions, overrides, and exact upstream per-listener support are deferred; this is not a complete WAF interface.
- creation_enabled defaults true and combines with enabled_resources.web_application_firewall_policies for creation.
- is_existing_resource defaults false; true requires creation_enabled=false and identifies an unmanaged reference regardless of the family gate.
- resource_group_key selects the parent from resource_groups in both modes. Existing references require an explicit non-empty name; creation may use the family naming template.
- location falls back to the root location; tags replaces root tags when supplied. These settings apply only to creation.
Existing references do not import resources or grant property, child-resource, or association ownership. Disabled non-existing entries may omit identity fields and are unavailable to dependants.
Switching a managed entry to existing or disabled can plan its destruction; relinquishing management requires a separate state-preserving transition.
lock_key optionally selects resource_locks; enabled locks require this resource to be managed here.
DESCRIPTION
  nullable    = false

  validation {
    condition     = alltrue([for key, value in var.web_application_firewall_policies : value == null ? false : trimspace(key) != "" && !(value.is_existing_resource && value.creation_enabled)])
    error_message = "WAF policy entries must be non-null, have non-empty keys, and set creation_enabled=false when is_existing_resource=true."
  }
  validation {
    condition = alltrue([
      for value in var.web_application_firewall_policies : value == null ? false : (
        value.is_existing_resource ?
        contains(keys(var.resource_groups), value.resource_group_key) && trimspace(value.name) != "" :
        !value.creation_enabled || !lookup(var.enabled_resources, "web_application_firewall_policies", false) || contains(keys(var.resource_groups), value.resource_group_key)
      )
    ])
    error_message = "WAF policies selected for creation require a known resource_group_key; existing references also require an explicit non-empty name, regardless of creation gates."
  }

  validation {
    condition = alltrue([
      for value in var.web_application_firewall_policies : value == null ? false :
      value.lock_key == "" ? true : lookup(var.resource_locks, value.lock_key, null) == null ? false :
      !value.is_existing_resource || !var.resource_locks[value.lock_key].enabled
    ])
    error_message = "lock_key must select a known descriptor; enabled locks cannot target unmanaged resource references."
  }
}
