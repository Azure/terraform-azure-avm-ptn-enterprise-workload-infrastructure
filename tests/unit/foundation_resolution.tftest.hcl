mock_provider "azapi" {}
mock_provider "random" {}

variables {
  enable_telemetry = false
  location         = "eastus2"
  tags             = { environment = "test", owner = "platform" }
  subscriptions    = { workload = "00000000-0000-0000-0000-000000000001" }
  resource_groups = {
    foundation = { subscription_key = "workload" }
  }
  virtual_networks = {
    core = { resource_group_key = "foundation", address_space = ["10.10.0.0/16"] }
  }
  subnets = {
    application = { virtual_network_key = "core", address_prefixes = ["10.10.1.0/24"] }
  }
}

run "resolves_default_scope_chain_and_persists_outputs" {
  command = apply

  override_resource {
    target = module.resource_groups["foundation"].azapi_resource.this
    values = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/provider-rg" }
  }
  override_resource {
    target = module.virtual_networks["core"].azapi_resource.vnet
    values = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/provider-rg/providers/Microsoft.Network/virtualNetworks/provider-vnet" }
  }
  override_resource {
    target = module.virtual_networks["core"].module.subnet["application"].azapi_resource.subnet[0]
    values = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/provider-rg/providers/Microsoft.Network/virtualNetworks/provider-vnet/subnets/provider-subnet" }
  }

  assert {
    condition = (
      output.resolved_resource_groups["foundation"].resource_id != output.resolved_resource_groups["foundation"].planned_resource_id &&
      output.resolved_virtual_networks["core"].parent_id == output.resolved_resource_groups["foundation"].resource_id &&
      output.resolved_virtual_networks["core"].resource_id != output.resolved_virtual_networks["core"].planned_resource_id &&
      output.resolved_subnets["application"].parent_id == output.resolved_virtual_networks["core"].resource_id &&
      output.resolved_subnets["application"].resource_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/provider-rg/providers/Microsoft.Network/virtualNetworks/provider-vnet/subnets/provider-subnet"
    )
    error_message = "Managed identities and dependencies must follow provider/module outputs, not the deliberately different planned IDs."
  }

  assert {
    condition = (
      output.resolved_subscriptions["workload"].planned_resource_id == "/subscriptions/00000000-0000-0000-0000-000000000001" &&
      output.resolved_resource_groups["foundation"].planned_parent_id == output.resolved_subscriptions["workload"].planned_resource_id &&
      output.resolved_resource_groups["foundation"].planned_resource_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-foundation" &&
      output.resolved_virtual_networks["core"].planned_parent_id == output.resolved_resource_groups["foundation"].planned_resource_id &&
      output.resolved_virtual_networks["core"].planned_resource_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-foundation/providers/Microsoft.Network/virtualNetworks/vnet-core" &&
      output.resolved_subnets["application"].planned_parent_id == output.resolved_virtual_networks["core"].planned_resource_id &&
      output.resolved_subnets["application"].planned_resource_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-foundation/providers/Microsoft.Network/virtualNetworks/vnet-core/subnets/snet-application"
    )
    error_message = "Each planned identity must use its selected actual parent, never a resource alias in place of a rendered name."
  }
  assert {
    condition = (
      output.resolved_subnets["application"].subscription_key == "workload" &&
      output.resolved_subnets["application"].subscription_id == "00000000-0000-0000-0000-000000000001" &&
      output.resolved_subnets["application"].resource_group_key == "foundation" &&
      output.resolved_resource_groups["foundation"].mode == "managed" &&
      output.resolved_virtual_networks["core"].create &&
      output.resolved_subnets["application"].create &&
      output.resolved_subnets["application"].available &&
      output.resolved_resource_groups["foundation"].location == "eastus2" &&
      output.resolved_virtual_networks["core"].location == "eastus2" &&
      output.resolved_resource_groups["foundation"].tags == tomap({ environment = "test", owner = "platform" }) &&
      output.resolved_virtual_networks["core"].tags == tomap({ environment = "test", owner = "platform" })
    )
    error_message = "Resolution must inherit subscription ancestry and module defaults while retaining effective ownership/creation eligibility."
  }
}

run "renders_repeated_context_tokens_and_resource_aliases" {
  command = plan
  variables {
    naming_context = { environment = "qa", region = "eus2" }
    naming_conventions = {
      resource_groups  = "{environment}-{resource_key}-{region}-{environment}"
      virtual_networks = "network-{region}-{resource_key}"
      subnets          = "{environment}-subnet-{resource_key}"
    }
  }
  assert {
    condition = (
      output.resolved_resource_groups["foundation"].name == "qa-foundation-eus2-qa" &&
      output.resolved_virtual_networks["core"].name == "network-eus2-core" &&
      output.resolved_subnets["application"].planned_resource_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/qa-foundation-eus2-qa/providers/Microsoft.Network/virtualNetworks/network-eus2-core/subnets/qa-subnet-application"
    )
    error_message = "Literal token substitution must handle repeated tokens and propagate rendered parent names through the scope chain."
  }
}

run "explicit_names_bypass_unused_invalid_templates" {
  command = plan
  variables {
    naming_conventions = {
      resource_groups  = "{unused}"
      virtual_networks = "{unused}"
      subnets          = "{unused}"
    }
    resource_groups = { foundation = { subscription_key = "workload", name = "explicit-rg" } }
    virtual_networks = {
      core = { resource_group_key = "foundation", name = "explicit-vnet", address_space = ["10.10.0.0/16"] }
    }
    subnets = {
      application = { virtual_network_key = "core", name = "explicit-subnet", address_prefixes = ["10.10.1.0/24"] }
    }
  }
  assert {
    condition     = output.resolved_subnets["application"].planned_resource_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/explicit-rg/providers/Microsoft.Network/virtualNetworks/explicit-vnet/subnets/explicit-subnet"
    error_message = "Explicit names must take precedence without evaluating an unused naming template."
  }
}

run "location_and_tags_use_root_fallback_not_parent_inheritance" {
  command = plan
  variables {
    resource_groups = {
      foundation = { subscription_key = "workload", location = "westus2", tags = { team = "networking" } }
    }
    virtual_networks = {
      core = { resource_group_key = "foundation", address_space = ["10.10.0.0/16"], tags = {} }
    }
  }
  assert {
    condition = (
      output.resolved_resource_groups["foundation"].location == "westus2" &&
      output.resolved_virtual_networks["core"].location == "eastus2" &&
      output.resolved_resource_groups["foundation"].tags == tomap({ team = "networking" }) &&
      length(output.resolved_virtual_networks["core"].tags) == 0
    )
    error_message = "Resource overrides replace root defaults; RG location/tags are not inherited by a VNet and an empty tag map stays empty."
  }
}

run "vnets_support_explicit_location_and_tag_overrides" {
  command = plan
  variables {
    virtual_networks = {
      core = { resource_group_key = "foundation", address_space = ["10.10.0.0/16"], location = "centralus", tags = { service = "network" } }
    }
  }
  assert {
    condition = (
      output.resolved_virtual_networks["core"].location == "centralus" &&
      output.resolved_virtual_networks["core"].tags == tomap({ service = "network" })
    )
    error_message = "VNet-level overrides must replace module defaults."
  }
}

run "module_arguments_preserve_nondefault_network_and_subnet_mappings" {
  command = plan
  variables {
    resource_groups = {
      foundation = { subscription_key = "workload", name = "shared", creation_enabled = false, is_existing_resource = true }
    }
    resource_locks = { network = { kind = "CanNotDelete" } }
    ddos_protection_plans = {
      shared = { resource_group_key = "foundation", name = "shared-ddos", creation_enabled = false, is_existing_resource = true }
    }
    nat_gateways = {
      shared = { resource_group_key = "foundation", name = "shared-nat", creation_enabled = false, is_existing_resource = true }
    }
    network_security_groups = {
      shared = { resource_group_key = "foundation", name = "shared-nsg", creation_enabled = false, is_existing_resource = true }
    }
    route_tables = {
      shared = { resource_group_key = "foundation", name = "shared-routes", creation_enabled = false, is_existing_resource = true }
    }
    virtual_networks = {
      core = {
        resource_group_key       = "foundation"
        address_space            = ["10.10.0.0/16"]
        dns_servers              = ["10.10.0.9", "10.10.0.4"]
        ddos_protection_plan_key = "shared"
        lock_key                 = "network"
      }
      secondary = { resource_group_key = "foundation", address_space = ["10.20.0.0/16"] }
    }
    subnets = {
      application = {
        virtual_network_key               = "core"
        address_prefixes                  = ["10.10.2.0/24", "10.10.1.0/24"]
        private_endpoint_network_policies = "Enabled"
        service_endpoints                 = ["Microsoft.Storage", "Microsoft.KeyVault"]
        nat_gateway_key                   = "shared"
        network_security_group_key        = "shared"
        route_table_key                   = "shared"
        delegations = {
          web = { service_name = "Microsoft.Web/serverFarms" }
        }
      }
      secondary = { virtual_network_key = "secondary", address_prefixes = ["10.20.1.0/24"] }
      existing  = { virtual_network_key = "core", name = "existing", creation_enabled = false, is_existing_resource = true }
      disabled  = { creation_enabled = false }
    }
  }
  assert {
    condition = (
      local.virtual_network_module_arguments["core"].parent_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared" &&
      local.virtual_network_module_arguments["core"].address_space == toset(["10.10.0.0/16"]) &&
      local.virtual_network_module_arguments["core"].dns_servers.dns_servers == tolist(["10.10.0.4", "10.10.0.9"]) &&
      local.virtual_network_module_arguments["core"].ddos_protection_plan.id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/ddosProtectionPlans/shared-ddos" &&
      local.virtual_network_module_arguments["core"].ddos_protection_plan.enable &&
      local.virtual_network_module_arguments["core"].lock.kind == "CanNotDelete" &&
      local.virtual_network_module_arguments["core"].ipam_pools == null
    )
    error_message = "VNet argument extraction must preserve actual parent scope, CIDRs, sorted DNS, existing DDoS selection, and enabled locks."
  }
  assert {
    condition = (
      keys(local.virtual_network_module_arguments["core"].subnets) == ["application"] &&
      keys(local.virtual_network_module_arguments["secondary"].subnets) == ["secondary"] &&
      local.virtual_network_module_arguments["core"].subnets["application"].address_prefixes == tolist(["10.10.1.0/24", "10.10.2.0/24"]) &&
      local.virtual_network_module_arguments["core"].subnets["application"].private_endpoint_network_policies == "Enabled" &&
      local.virtual_network_module_arguments["core"].subnets["application"].service_endpoints == toset(["Microsoft.Storage", "Microsoft.KeyVault"]) &&
      local.virtual_network_module_arguments["core"].subnets["application"].delegations[0].name == "web" &&
      local.virtual_network_module_arguments["core"].subnets["application"].delegations[0].service_delegation.name == "Microsoft.Web/serverFarms" &&
      local.virtual_network_module_arguments["core"].subnets["application"].nat_gateway.id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/natGateways/shared-nat" &&
      local.virtual_network_module_arguments["core"].subnets["application"].network_security_group.id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/networkSecurityGroups/shared-nsg" &&
      local.virtual_network_module_arguments["core"].subnets["application"].route_table.id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/routeTables/shared-routes" &&
      local.virtual_network_module_arguments["core"].subnets["application"].retry == var.retry &&
      local.virtual_network_module_arguments["core"].subnets["application"].timeouts == var.timeouts
    )
    error_message = "Subnet shaping must preserve associations, delegations, controls, sorting and parent filtering while excluding existing/disabled entries."
  }
}

run "module_arguments_preserve_ipam_and_optional_omission" {
  command = plan
  # Do not reuse the earlier non-IPAM apply's null mocked VNet output.
  state_key = "ipam_argument_mapping"
  override_resource {
    target          = module.virtual_networks["core"].azapi_resource.vnet
    override_during = plan
    values = {
      id     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/provider-rg/providers/Microsoft.Network/virtualNetworks/provider-vnet"
      output = { properties = { addressSpace = { addressPrefixes = ["10.10.0.0/16"] } } }
    }
  }
  variables {
    resource_locks = { disabled = { enabled = false, kind = "ReadOnly" } }
    virtual_networks = {
      core = {
        resource_group_key               = "foundation"
        ddos_protection_plan_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/ddosProtectionPlans/direct"
        lock_key                         = "disabled"
        ipam_pool_prefix_allocations = {
          workload = {
            pool_resource_id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/networkManagers/manager/ipamPools/pool"
            number_of_ip_addresses = 256
          }
        }
      }
    }
  }
  assert {
    condition = (
      local.virtual_network_module_arguments["core"].address_space == null &&
      local.virtual_network_module_arguments["core"].ipam_pools[0].number_of_ip_addresses == "256" &&
      local.virtual_network_module_arguments["core"].ipam_pools[0].id == var.virtual_networks["core"].ipam_pool_prefix_allocations["workload"].pool_resource_id &&
      local.virtual_network_module_arguments["core"].ddos_protection_plan.id == var.virtual_networks["core"].ddos_protection_plan_resource_id &&
      local.virtual_network_module_arguments["core"].dns_servers == null &&
      local.virtual_network_module_arguments["core"].lock == null &&
      local.virtual_network_module_arguments["core"].subnets["application"].nat_gateway == null &&
      local.virtual_network_module_arguments["core"].subnets["application"].network_security_group == null &&
      local.virtual_network_module_arguments["core"].subnets["application"].route_table == null &&
      length(local.virtual_network_module_arguments["core"].subnets["application"].delegations) == 0
    )
    error_message = "IPAM must retain string counts and omit explicit CIDRs; direct DDoS and absent/disabled optional features must remain unchanged."
  }
}

run "managed_foundation_requires_location" {
  command = plan
  variables {
    location = null
    tags     = null
  }
  expect_failures = [var.location]
}

run "existing_chain_ignores_creation_gates_templates_and_writable_defaults" {
  command = plan
  variables {
    enabled_resources = {}
    naming_conventions = {
      resource_groups  = "{unused}"
      virtual_networks = "{unused}"
      subnets          = "{unused}"
    }
    resource_groups = {
      foundation = { creation_enabled = false, is_existing_resource = true, subscription_key = "workload", name = "Existing-RG", location = "westus2", tags = { ignored = "true" } }
    }
    virtual_networks = {
      core = { creation_enabled = false, is_existing_resource = true, resource_group_key = "foundation", name = "Existing-VNet" }
    }
    subnets = {
      application = { creation_enabled = false, is_existing_resource = true, virtual_network_key = "core", name = "Existing-Subnet" }
    }
  }
  assert {
    condition = (
      output.resolved_resource_groups["foundation"].mode == "existing" &&
      !output.resolved_resource_groups["foundation"].create &&
      output.resolved_resource_groups["foundation"].available &&
      output.resolved_resource_groups["foundation"].location == null &&
      output.resolved_resource_groups["foundation"].tags == null &&
      output.resolved_virtual_networks["core"].mode == "existing" &&
      !output.resolved_virtual_networks["core"].create &&
      output.resolved_virtual_networks["core"].location == null &&
      output.resolved_virtual_networks["core"].tags == null &&
      output.resolved_subnets["application"].mode == "existing" &&
      !output.resolved_subnets["application"].create &&
      output.resolved_subnets["application"].available &&
      output.resolved_subnets["application"].planned_resource_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/Existing-RG/providers/Microsoft.Network/virtualNetworks/Existing-VNet/subnets/Existing-Subnet"
    )
    error_message = "Existing references must retain explicit identity and availability without proposing location/tag writes or creation."
  }
  assert {
    condition     = length(module.resource_groups) == 0 && length(module.virtual_networks) == 0 && length(module.resource_group_locks) == 0 && length(module.subnet_locks) == 0
    error_message = "Existing catalogs must not instantiate resource owners or lock writers."
  }
}

run "managed_vnet_and_subnet_can_use_existing_resource_group" {
  command = plan
  variables {
    enabled_resources = { virtual_networks = true, subnets = true }
    resource_groups = {
      foundation = { creation_enabled = false, is_existing_resource = true, subscription_key = "workload", name = "shared-platform" }
    }
  }
  assert {
    condition = (
      !output.resolved_resource_groups["foundation"].create &&
      output.resolved_virtual_networks["core"].create &&
      output.resolved_subnets["application"].create &&
      output.resolved_virtual_networks["core"].planned_parent_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared-platform"
    )
    error_message = "An unmanaged RG is a valid scope for new top-level resources; subnet ownership remains with the managed VNet."
  }
}

run "disabled_families_require_no_identity_or_naming_tokens" {
  command = plan
  variables {
    enabled_resources = {}
    subscriptions     = {}
    naming_conventions = {
      resource_groups  = "{unused}"
      virtual_networks = "{unused}"
      subnets          = "{unused}"
    }
    resource_groups  = { dormant = {} }
    virtual_networks = { dormant = {} }
    subnets          = { dormant = {} }
  }
  assert {
    condition = (
      output.resolved_resource_groups["dormant"].mode == "disabled" &&
      !output.resolved_resource_groups["dormant"].create &&
      !output.resolved_resource_groups["dormant"].available &&
      output.resolved_resource_groups["dormant"].planned_resource_id == null &&
      output.resolved_virtual_networks["dormant"].planned_resource_id == null &&
      !output.resolved_virtual_networks["dormant"].available &&
      output.resolved_subnets["dormant"].name == null &&
      output.resolved_subnets["dormant"].planned_parent_id == null &&
      output.resolved_subnets["dormant"].planned_resource_id == null &&
      !output.resolved_subnets["dormant"].create
    )
    error_message = "Omitted family gates must leave stable disabled records, without invented names or planned resource IDs."
  }
  assert {
    condition     = length(module.resource_groups) == 0 && length(module.virtual_networks) == 0 && length(module.resource_group_locks) == 0 && length(module.subnet_locks) == 0
    error_message = "Disabled catalogs must not instantiate resource owners or lock writers."
  }
}

run "per_entry_creation_switches_disable_each_family" {
  command = plan
  variables {
    resource_groups  = { dormant = { creation_enabled = false } }
    virtual_networks = { dormant = { creation_enabled = false } }
    subnets          = { dormant = { creation_enabled = false } }
  }
  assert {
    condition = (
      output.resolved_resource_groups["dormant"].mode == "disabled" &&
      output.resolved_virtual_networks["dormant"].mode == "disabled" &&
      output.resolved_subnets["dormant"].mode == "disabled" &&
      output.resolved_subnets["dormant"].planned_resource_id == null
    )
    error_message = "Per-entry gates must disable entries even when family gates default to true."
  }
}

run "disabled_unrelated_branch_does_not_block_active_chain" {
  command = plan
  variables {
    resource_groups = {
      foundation = { subscription_key = "workload" }
      dormant    = { creation_enabled = false }
    }
    virtual_networks = {
      core    = { resource_group_key = "foundation", address_space = ["10.10.0.0/16"] }
      dormant = { creation_enabled = false }
    }
    subnets = {
      application = { virtual_network_key = "core", address_prefixes = ["10.10.1.0/24"] }
      dormant     = { creation_enabled = false }
    }
  }
  assert {
    condition = (
      output.resolved_resource_groups["foundation"].create &&
      output.resolved_virtual_networks["core"].create &&
      output.resolved_subnets["application"].create &&
      output.resolved_subnets["application"].planned_resource_id != null &&
      output.resolved_resource_groups["dormant"].planned_resource_id == null &&
      output.resolved_virtual_networks["dormant"].planned_resource_id == null &&
      output.resolved_subnets["dormant"].planned_resource_id == null
    )
    error_message = "An unrelated disabled branch must not erase or block the active branch's resolution."
  }
}

run "rejects_active_vnet_under_disabled_resource_group" {
  command = plan
  variables {
    resource_groups = { foundation = { creation_enabled = false, subscription_key = "workload", name = "not-available" } }
    subnets         = {}
  }
  expect_failures = [var.virtual_networks]
}

run "rejects_existing_subnet_with_disabled_parent_vnet" {
  command = plan
  variables {
    virtual_networks = { core = { creation_enabled = false, resource_group_key = "foundation", name = "not-available" } }
    subnets = {
      application = { creation_enabled = false, is_existing_resource = true, virtual_network_key = "core", name = "existing" }
    }
  }
  expect_failures = [output.resolved_subnets]
}

run "rejects_missing_subscription_alias_before_resolution" {
  command = plan
  variables {
    resource_groups  = { foundation = { subscription_key = "missing" } }
    virtual_networks = {}
    subnets          = {}
  }
  expect_failures = [var.resource_groups]
}

run "rejects_missing_vnet_parent_before_resolution" {
  command = plan
  variables {
    subnets = { application = { virtual_network_key = "missing", address_prefixes = ["10.10.1.0/24"] } }
  }
  expect_failures = [var.subnets]
}

run "rejects_missing_rg_naming_token" {
  command = plan
  variables {
    naming_conventions = { resource_groups = "{missing}-{resource_key}" }
    virtual_networks   = {}
    subnets            = {}
  }
  expect_failures = [var.naming_conventions]
}

run "rejects_malformed_vnet_template" {
  command = plan
  variables {
    naming_conventions = { virtual_networks = "vnet-{resource_key" }
    subnets            = {}
  }
  expect_failures = [var.naming_conventions]
}

run "context_values_are_not_recursively_interpreted_as_templates" {
  command = plan
  variables {
    naming_context     = { environment = "qa-{region}", region = "eus2" }
    naming_conventions = { resource_groups = "{environment}-{resource_key}" }
    virtual_networks   = {}
    subnets            = {}
  }
  expect_failures = [var.naming_conventions]
}

run "rejects_empty_resolved_subnet_name" {
  command = plan
  variables {
    naming_context     = { empty = "" }
    naming_conventions = { subnets = "{empty}" }
  }
  expect_failures = [var.naming_conventions]
}

run "different_subscriptions_resolve_independent_same_named_resources" {
  command = plan
  variables {
    subscriptions = {
      first  = "00000000-0000-0000-0000-00000000000A"
      second = "00000000-0000-0000-0000-00000000000B"
    }
    resource_groups = {
      first  = { subscription_key = "first", name = "same-rg" }
      second = { subscription_key = "second", name = "same-rg" }
    }
    virtual_networks = {
      first  = { resource_group_key = "first", name = "same-vnet", address_space = ["10.10.0.0/16"] }
      second = { resource_group_key = "second", name = "same-vnet", address_space = ["10.20.0.0/16"] }
    }
    subnets = {
      first  = { virtual_network_key = "first", name = "same-subnet", address_prefixes = ["10.10.1.0/24"] }
      second = { virtual_network_key = "second", name = "same-subnet", address_prefixes = ["10.20.1.0/24"] }
    }
  }
  assert {
    condition = (
      length(output.resolved_subnets) == 2 &&
      output.resolved_subnets["first"].subscription_id == "00000000-0000-0000-0000-00000000000a" &&
      output.resolved_subnets["second"].subscription_id == "00000000-0000-0000-0000-00000000000b" &&
      output.resolved_subnets["first"].planned_resource_id == "/subscriptions/00000000-0000-0000-0000-00000000000a/resourceGroups/same-rg/providers/Microsoft.Network/virtualNetworks/same-vnet/subnets/same-subnet" &&
      output.resolved_subnets["second"].planned_resource_id == "/subscriptions/00000000-0000-0000-0000-00000000000b/resourceGroups/same-rg/providers/Microsoft.Network/virtualNetworks/same-vnet/subnets/same-subnet"
    )
    error_message = "Separate subscription branches must retain distinct ancestry and stable input keys even when all Azure names match."
  }
}

run "empty_catalogs_resolve_to_empty_outputs" {
  command = plan
  variables {
    subscriptions    = {}
    resource_groups  = {}
    virtual_networks = {}
    subnets          = {}
  }
  assert {
    condition = (
      length(output.resolved_subscriptions) == 0 &&
      length(output.resolved_resource_groups) == 0 &&
      length(output.resolved_virtual_networks) == 0 &&
      length(output.resolved_subnets) == 0
    )
    error_message = "Empty catalogs must remain empty without synthetic resource instances."
  }
}

run "entry_locations_allow_omitting_root_location_without_inventing_tags" {
  command = plan
  variables {
    location = null
    tags     = null
    resource_groups = {
      foundation = { subscription_key = "workload", location = "eastus2" }
    }
    virtual_networks = {
      core = { resource_group_key = "foundation", address_space = ["10.10.0.0/16"], location = "westus2" }
    }
  }
  assert {
    condition     = output.resolved_resource_groups["foundation"].tags == null && output.resolved_virtual_networks["core"].tags == null
    error_message = "Explicit entry locations must satisfy provisioning without inventing root location or tag defaults."
  }
}

run "rejects_delegation_actions_not_supported_by_pinned_owner" {
  command = plan
  variables {
    subnets = {
      application = {
        virtual_network_key = "core"
        address_prefixes    = ["10.10.1.0/24"]
        delegations = {
          apps = { service_name = "Microsoft.Web/serverFarms", actions = ["Microsoft.Network/virtualNetworks/subnets/action"] }
        }
      }
    }
  }
  expect_failures = [output.resolved_subnets]
}

run "rejects_associations_to_unwired_managed_owners" {
  command = plan
  variables {
    network_security_groups = { application = { resource_group_key = "foundation" } }
    subnets = {
      application = { virtual_network_key = "core", address_prefixes = ["10.10.1.0/24"], network_security_group_key = "application" }
    }
  }
  expect_failures = [output.resolved_subnets]
}

run "creates_scope_local_group_and_subnet_locks" {
  command = apply
  override_resource {
    target = module.resource_groups["foundation"].azapi_resource.this
    values = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/provider-rg" }
  }
  override_resource {
    target = module.virtual_networks["core"].azapi_resource.vnet
    values = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/provider-rg/providers/Microsoft.Network/virtualNetworks/provider-vnet" }
  }
  override_resource {
    target = module.virtual_networks["core"].module.subnet["application"].azapi_resource.subnet[0]
    values = { id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/provider-rg/providers/Microsoft.Network/virtualNetworks/provider-vnet/subnets/provider-subnet" }
  }
  variables {
    resource_locks = { critical = { kind = "ReadOnly" } }
    resource_groups = {
      foundation = { subscription_key = "workload", lock_key = "critical" }
    }
    subnets = {
      application = { virtual_network_key = "core", address_prefixes = ["10.10.1.0/24"], lock_key = "critical" }
    }
  }
  assert {
    condition = (
      length(module.resource_group_locks) == 1 &&
      length(module.subnet_locks) == 1 &&
      local.resource_group_locks_to_create["foundation"].parent_id == output.resolved_resource_groups["foundation"].resource_id &&
      local.subnet_locks_to_create["application"].parent_id == output.resolved_subnets["application"].resource_id &&
      contains(local.resource_group_locks_to_create["foundation"].child_resource_ids, output.resolved_subnets["application"].resource_id)
    )
    error_message = "Only selected managed scopes may receive locks, using actual IDs and descendant dependencies."
  }
  assert {
    condition = (
      local.resource_group_lock_module_arguments["foundation"].name == "lock-ReadOnly" &&
      local.subnet_lock_module_arguments["application"].name == "lock-ReadOnly" &&
      contains(local.resource_group_lock_module_arguments["foundation"].child_resource_ids, module.subnet_locks["application"].resource_id) &&
      contains(local.resource_group_lock_module_arguments["foundation"].child_resource_ids, module.virtual_networks["core"].resource_id) &&
      contains(local.resource_group_lock_module_arguments["foundation"].child_resource_ids, output.resolved_subnets["application"].resource_id)
    )
    error_message = "RG lock arguments must retain actual descendant and subnet-lock outputs without moving these dependencies into RG creation."
  }
}

run "rejects_child_lock_under_readonly_vnet" {
  command = plan
  variables {
    resource_locks = { critical = { kind = "ReadOnly" } }
    virtual_networks = {
      core = { resource_group_key = "foundation", address_space = ["10.10.0.0/16"], lock_key = "critical" }
    }
    subnets = {
      application = { virtual_network_key = "core", address_prefixes = ["10.10.1.0/24"], lock_key = "critical" }
    }
  }
  expect_failures = [var.subnets]
}
