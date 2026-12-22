mock_provider "azapi" {
  mock_data "azapi_resource" {
    defaults = {
      output = { properties = { addressPrefix = "10.20.1.0/24" } }
    }
  }
}
mock_provider "random" {}

variables {
  enable_telemetry  = false
  location          = "eastus2"
  enabled_resources = { network_security_groups = true }
  subscriptions     = { workload = "00000000-0000-0000-0000-000000000001" }
  resource_groups = {
    foundation = { is_existing_resource = true, creation_enabled = false, subscription_key = "workload", name = "existing-rg" }
  }
  virtual_networks = {
    core = { is_existing_resource = true, creation_enabled = false, resource_group_key = "foundation", name = "existing-vnet" }
  }
  subnets = {
    application = { is_existing_resource = true, creation_enabled = false, virtual_network_key = "core", name = "existing-subnet", address_prefixes = ["192.0.2.0/24"] }
    unused      = { is_existing_resource = true, creation_enabled = false, virtual_network_key = "core", name = "unused-subnet" }
  }
  network_security_groups = {
    application = { resource_group_key = "foundation", security_rules = ["inbound", "outbound"] }
    replica     = { resource_group_key = "foundation", security_rules = ["inbound"] }
  }
  network_security_rules = {
    inbound = {
      priority = 100
      allow = { in = {
        from = { subnet = { network_name = "core", subnet_name = "application" } }
      } }
    }
    outbound = {
      priority = 100
      allow = { out = {
        to = { subnet = { network_name = "core", subnet_name = "application" } }
      } }
    }
  }
}

run "reads_once_at_plan_and_normalizes_singular_prefix" {
  command = plan

  assert {
    condition = (
      length(data.azapi_resource.existing_subnets) == 1 &&
      data.azapi_resource.existing_subnets["application"].resource_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/existing-rg/providers/Microsoft.Network/virtualNetworks/existing-vnet/subnets/existing-subnet" &&
      local.network_security_rule_subnet_prefixes["application"] == tolist(["10.20.1.0/24"]) &&
      output.resolved_subnets["application"].address_prefixes == tolist(["10.20.1.0/24"]) &&
      output.resolved_subnets["unused"].address_prefixes == null
    )
    error_message = "Repeated source/destination selectors must share one plan-time read, ignore configured existing CIDRs, and leave unreferenced subnets unread."
  }
}

run "normalizes_plural_dual_stack_prefixes" {
  command = plan
  override_data {
    target = data.azapi_resource.existing_subnets["application"]
    values = { output = { properties = { addressPrefix = null, addressPrefixes = ["fd00::/64", "10.20.1.0/24", "10.20.1.0/24"] } } }
  }
  assert {
    condition     = local.network_security_rule_subnet_prefixes["application"] == tolist(["10.20.1.0/24", "fd00::/64"])
    error_message = "Plural prefixes must preserve IPv4/IPv6 CIDRs, be deduplicated and sorted, and tolerate a null singular field."
  }
}

run "combines_both_response_fields" {
  command = plan
  override_data {
    target = data.azapi_resource.existing_subnets["application"]
    values = { output = { properties = { addressPrefix = "10.20.1.0/24", addressPrefixes = ["10.20.2.0/24", "10.20.1.0/24"] } } }
  }
  assert {
    condition     = local.network_security_rule_subnet_prefixes["application"] == tolist(["10.20.1.0/24", "10.20.2.0/24"])
    error_message = "Both returned fields must contribute prefixes without duplicate CIDRs."
  }
}

run "rejects_empty_azure_prefixes" {
  command = plan
  override_data {
    target = data.azapi_resource.existing_subnets["application"]
    values = { output = { properties = { addressPrefix = null, addressPrefixes = [] } } }
  }
  expect_failures = [output.resolved_subnets]
}

run "rejects_missing_azure_prefixes" {
  command = plan
  override_data {
    target = data.azapi_resource.existing_subnets["application"]
    values = { output = { properties = {} } }
  }
  expect_failures = [output.resolved_subnets]
}

run "rejects_invalid_azure_prefix" {
  command = plan
  override_data {
    target = data.azapi_resource.existing_subnets["application"]
    values = { output = { properties = { addressPrefix = "*" } } }
  }
  expect_failures = [output.resolved_subnets]
}

run "unused_rules_and_disabled_groups_do_not_read" {
  command = plan
  variables {
    network_security_groups = {
      application = { creation_enabled = false, security_rules = ["inbound"] }
      replica     = { creation_enabled = false, security_rules = ["outbound"] }
    }
  }
  assert {
    condition     = length(data.azapi_resource.existing_subnets) == 0 && length(local.network_security_rule_subnet_prefixes) == 0
    error_message = "Rules not selected by active managed NSGs must not cause Azure reads."
  }
}

run "family_disabled_groups_do_not_read" {
  command = plan
  variables {
    enabled_resources = {}
  }
  assert {
    condition     = length(data.azapi_resource.existing_subnets) == 0
    error_message = "Disabling the NSG family must remove all rule-driven lookups."
  }
}

run "managed_prefixes_are_known_without_subnet_reads" {
  command = plan
  variables {
    enabled_resources = { network_security_groups = true, virtual_networks = true, subnets = true }
    virtual_networks = {
      core = { resource_group_key = "foundation", address_space = ["10.20.0.0/16"] }
    }
    subnets = {
      application = { virtual_network_key = "core", address_prefixes = ["10.20.2.0/24", "10.20.1.0/24"] }
    }
  }
  assert {
    condition     = length(data.azapi_resource.existing_subnets) == 0 && local.network_security_rule_subnet_prefixes["application"] == tolist(["10.20.1.0/24", "10.20.2.0/24"])
    error_message = "Managed subnet rule prefixes must resolve at plan time from inputs, without reading a not-yet-created subnet."
  }
}

run "existing_read_does_not_wait_for_managed_parent_output" {
  command = plan
  variables {
    enabled_resources = { network_security_groups = true, virtual_networks = true }
    virtual_networks = {
      core = { resource_group_key = "foundation", name = "existing-vnet", address_space = ["10.20.0.0/16"] }
    }
  }
  assert {
    condition     = local.network_security_rule_subnet_prefixes["application"] == tolist(["10.20.1.0/24"])
    error_message = "An existing subnet lookup must use input-derived identity, even when its parent is managed and its output ID is unknown during planning."
  }
}

run "rejects_disabled_subnet_reference" {
  command = plan
  variables {
    subnets = { application = { creation_enabled = false, virtual_network_key = "core" } }
  }
  expect_failures = [output.resolved_subnets]
}

run "rejects_wrong_vnet_for_subnet_reference" {
  command = plan
  variables {
    virtual_networks = {
      core  = { is_existing_resource = true, creation_enabled = false, resource_group_key = "foundation", name = "existing-vnet" }
      other = { is_existing_resource = true, creation_enabled = false, resource_group_key = "foundation", name = "other-vnet" }
    }
    network_security_rules = {
      inbound  = { priority = 100, allow = { in = { from = { subnet = { network_name = "other", subnet_name = "application" } } } } }
      outbound = { priority = 100, allow = { out = {} } }
    }
  }
  expect_failures = [output.resolved_subnets]
}
