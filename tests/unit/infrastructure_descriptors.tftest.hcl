mock_provider "azapi" {}
mock_provider "random" {}

variables {
  enable_telemetry = false
  location         = "eastus2"
  subscriptions    = { shared = "00000000-0000-0000-0000-000000000001" }
  resource_groups = {
    shared = { creation_enabled = false, is_existing_resource = true, name = "shared", subscription_key = "shared" }
  }
  virtual_networks = {
    first  = { resource_group_key = "shared", name = "first", address_space = ["10.1.0.0/16"] }
    second = { resource_group_key = "shared", name = "second", address_space = ["10.2.0.0/16"] }
  }
}

run "managed_resources_in_existing_group_can_select_locks" {
  command = plan
  variables {
    resource_locks          = { critical = { kind = "CanNotDelete" } }
    network_security_groups = { workload = { resource_group_key = "shared", lock_key = "critical" } }
  }
}

run "rejects_locking_unmanaged_scope" {
  command = plan
  variables {
    resource_locks = { critical = {} }
    resource_groups = {
      shared = { creation_enabled = false, is_existing_resource = true, name = "shared", subscription_key = "shared", lock_key = "critical" }
    }
  }
  expect_failures = [var.resource_groups]
}

run "disabled_descriptor_does_not_lock_unmanaged_scope" {
  command = plan
  variables {
    resource_locks = { none = { enabled = false } }
    resource_groups = {
      shared = { creation_enabled = false, is_existing_resource = true, name = "shared", subscription_key = "shared", lock_key = "none" }
    }
  }
}

run "rejects_unknown_lock_descriptor" {
  command = plan
  variables {
    network_security_groups = { workload = { resource_group_key = "shared", lock_key = "missing" } }
  }
  expect_failures = [var.network_security_groups]
}

run "rejects_invalid_lock_kind" {
  command = plan
  variables {
    resource_locks = { invalid = { kind = "Delete" } }
  }
  expect_failures = [var.resource_locks]
}

run "rejects_managed_ddos_attachment_until_its_owner_is_wired" {
  command = plan
  variables {
    ddos_protection_plans = {
      managed  = { resource_group_key = "shared" }
      existing = { resource_group_key = "shared", creation_enabled = false, is_existing_resource = true, name = "existing" }
    }
    virtual_networks = {
      first = { resource_group_key = "shared", address_space = ["10.1.0.0/16"], ddos_protection_plan_key = "managed" }
    }
    public_ip_addresses = {
      protected = { resource_group_key = "shared", ddos_protection_mode = "Enabled", ddos_protection_plan_key = "existing" }
    }
  }
  expect_failures = [output.resolved_virtual_networks]
}

run "rejects_unavailable_ddos_plan" {
  command = plan
  variables {
    ddos_protection_plans = { disabled = { creation_enabled = false } }
    virtual_networks = {
      first = { resource_group_key = "shared", address_space = ["10.1.0.0/16"], ddos_protection_plan_key = "disabled" }
    }
  }
  expect_failures = [var.virtual_networks]
}

run "accepts_ipam_without_static_address_space" {
  command = plan
  variables {
    virtual_networks = {
      pooled = {
        resource_group_key = "shared"
        ipam_pool_prefix_allocations = {
          ipv4 = {
            pool_resource_id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/networkManagers/shared/ipamPools/workload"
            number_of_ip_addresses = 256
          }
        }
      }
    }
  }
}

run "rejects_competing_static_and_ipam_address_owners" {
  command = plan
  variables {
    virtual_networks = {
      invalid = {
        resource_group_key = "shared"
        address_space      = ["10.1.0.0/16"]
        ipam_pool_prefix_allocations = {
          ipv4 = {
            pool_resource_id       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/networkManagers/shared/ipamPools/workload"
            number_of_ip_addresses = 256
          }
        }
      }
    }
  }
  expect_failures = [var.virtual_networks]
}

run "rejects_invalid_ipam_pool_and_fractional_count" {
  command = plan
  variables {
    virtual_networks = {
      invalid = {
        resource_group_key           = "shared"
        ipam_pool_prefix_allocations = { ipv4 = { pool_resource_id = "/invalid", number_of_ip_addresses = 1.5 } }
      }
    }
  }
  expect_failures = [var.virtual_networks]
}

run "accepts_reciprocal_peering_with_directional_gateway_overrides" {
  command = plan
  variables {
    virtual_network_peerings = {
      hub_spoke = {
        local_virtual_network_key  = "first"
        remote_virtual_network_key = "second"
        local_settings             = { allow_gateway_transit = true }
        remote_settings            = { use_remote_gateways = true }
      }
    }
  }
}

run "peerings_are_allowed_on_unmanaged_vnets" {
  command = plan
  variables {
    virtual_networks = {
      first  = { creation_enabled = false, is_existing_resource = true, name = "first", resource_group_key = "shared" }
      second = { creation_enabled = false, is_existing_resource = true, name = "second", resource_group_key = "shared" }
    }
    virtual_network_peerings = {
      external = { local_virtual_network_key = "first", remote_virtual_network_key = "second", create_reverse_peering = false }
    }
  }
}

run "accepts_subnet_peering_by_actual_parent_keys" {
  command = plan
  variables {
    subnets = {
      first  = { virtual_network_key = "first", address_prefixes = ["10.1.0.0/24"] }
      second = { virtual_network_key = "second", address_prefixes = ["10.2.0.0/24"] }
    }
    virtual_network_peerings = {
      selected = {
        local_virtual_network_key      = "first"
        remote_virtual_network_key     = "second"
        peer_complete_virtual_networks = false
        local_subnet_keys              = ["first"]
        remote_subnet_keys             = ["second"]
      }
    }
  }
}

run "rejects_subnet_from_wrong_peering_side" {
  command = plan
  variables {
    subnets = { first = { virtual_network_key = "first", address_prefixes = ["10.1.0.0/24"] } }
    virtual_network_peerings = {
      invalid = {
        local_virtual_network_key      = "first"
        remote_virtual_network_key     = "second"
        peer_complete_virtual_networks = false
        local_subnet_keys              = ["first"]
        remote_subnet_keys             = ["first"]
      }
    }
  }
  expect_failures = [var.virtual_network_peerings]
}

run "rejects_duplicate_reverse_pair_definitions" {
  command = plan
  variables {
    subnets = {
      first  = { virtual_network_key = "first", address_prefixes = ["10.1.0.0/24"] }
      second = { virtual_network_key = "second", address_prefixes = ["10.2.0.0/24"] }
    }
    virtual_network_peerings = {
      first  = { local_virtual_network_key = "first", remote_virtual_network_key = "second" }
      second = { local_virtual_network_key = "second", remote_virtual_network_key = "first", peer_complete_virtual_networks = false, local_subnet_keys = ["second"], remote_subnet_keys = ["first"] }
    }
  }
  expect_failures = [var.virtual_network_peerings]
}

run "rejects_new_subnet_under_unmanaged_vnet" {
  command = plan
  variables {
    virtual_networks = { existing = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
    subnets          = { forbidden = { virtual_network_key = "existing", address_prefixes = ["10.1.0.0/24"] } }
  }
  expect_failures = [var.subnets]
}

run "rejects_association_changes_on_unmanaged_subnet" {
  command = plan
  variables {
    network_security_groups = { managed = { resource_group_key = "shared" } }
    subnets = {
      existing = { creation_enabled = false, is_existing_resource = true, name = "existing", virtual_network_key = "first", network_security_group_key = "managed" }
    }
  }
  expect_failures = [var.subnets]
}

run "rejects_rules_on_unmanaged_nsg" {
  command = plan
  variables {
    network_security_rules = { denyall = { priority = 100, deny = { in = {} } } }
    network_security_groups = {
      existing = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared", security_rules = ["denyall"] }
    }
  }
  expect_failures = [var.network_security_groups]
}

run "rejects_routes_on_unmanaged_table" {
  command = plan
  variables {
    routes = { local = { address_prefix = "10.0.0.0/8", next_hop_type = "VnetLocal" } }
    route_tables = {
      existing = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared", routes = ["local"] }
    }
  }
  expect_failures = [var.route_tables]
}

run "private_link_dns_defaults_to_fallback_ordinary_zones_do_not" {
  command = plan
  variables {
    private_link_dns_zones = {
      blob = { name = "privatelink.blob.core.windows.net", resource_group_key = "shared", virtual_network_links = { workload = { virtual_network_key = "first" } } }
    }
    private_dns_zones = {
      custom = { resource_group_key = "shared", virtual_network_links = { workload = { virtual_network_key = "first" } } }
    }
  }
  assert {
    condition     = var.private_link_dns_zones["blob"].virtual_network_links["workload"].resolution_policy == "NxDomainRedirect" && var.private_dns_zones["custom"].virtual_network_links["workload"].resolution_policy == "Default"
    error_message = "Public DNS fallback must default on only for Private Link-associated zones."
  }
}

run "rejects_fallback_on_ordinary_zone" {
  command = plan
  variables {
    private_dns_zones = {
      invalid = { resource_group_key = "shared", virtual_network_links = { workload = { virtual_network_key = "first", resolution_policy = "NxDomainRedirect" } } }
    }
  }
  expect_failures = [var.private_dns_zones]
}

run "rejects_link_creation_under_unmanaged_zone" {
  command = plan
  variables {
    private_link_dns_zones = {
      existing = { creation_enabled = false, is_existing_resource = true, name = "privatelink.blob.core.windows.net", resource_group_key = "shared", virtual_network_links = { workload = { virtual_network_key = "first" } } }
    }
  }
  expect_failures = [var.private_link_dns_zones]
}
