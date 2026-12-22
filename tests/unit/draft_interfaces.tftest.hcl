mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = {
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
    }
  }
}

mock_provider "random" {}

variables {
  enable_telemetry = false
  location         = "eastus2"
}

run "accepts_vnet_catalog_without_starter_inputs" {
  command = plan

  variables {
    subscriptions = { workload = "00000000-0000-0000-0000-000000000001" }
    resource_groups = {
      workload = { subscription_key = "workload" }
    }
    virtual_networks = {
      workload = {
        address_space      = ["10.254.0.0/16"]
        resource_group_key = "workload"
      }
    }
  }
}

run "requires_location_with_telemetry_enabled" {
  command = plan

  variables {
    enable_telemetry = true
    location         = null
  }

  expect_failures = [var.location]
}

run "accepts_references_without_creation_fields" {
  command = plan

  variables {
    enabled_resources = {
      resource_groups   = true
      virtual_networks  = true
      private_endpoints = true
    }
    subscriptions = { shared = "00000000-0000-0000-0000-000000000001" }
    resource_groups = {
      shared = {
        creation_enabled     = false
        is_existing_resource = true
        name                 = "shared"
        subscription_key     = "shared"
      }
    }
    virtual_networks = {
      shared = {
        creation_enabled     = false
        is_existing_resource = true
        name                 = "shared"
        resource_group_key   = "shared"
      }
    }
    subnets = {
      shared = {
        creation_enabled     = false
        is_existing_resource = true
        name                 = "shared"
        virtual_network_key  = "shared"
      }
    }
  }
}

run "accepts_disabled_creation_without_parent_keys" {
  command = plan

  variables {
    enabled_resources = { resource_groups = true }
    resource_groups = {
      disabled = { creation_enabled = false }
    }
    virtual_networks = {
      family_disabled = {}
    }
  }
}

run "rejects_non_guid_subscription" {
  command = plan

  variables {
    subscriptions = { production = "/subscriptions/00000000-0000-0000-0000-000000000001" }
  }

  expect_failures = [var.subscriptions]
}

run "rejects_unknown_resource_family" {
  command = plan

  variables {
    enabled_resources = { virtual_network = true }
  }

  expect_failures = [var.enabled_resources]
}

run "rejects_missing_subscription_alias_for_creation" {
  command = plan

  variables {
    enabled_resources = { resource_groups = true }
    resource_groups = {
      workload = { subscription_key = "missing" }
    }
  }

  expect_failures = [var.resource_groups]
}

run "rejects_existing_resource_group_without_explicit_name" {
  command = plan

  variables {
    enabled_resources = {}
    subscriptions     = { shared = "00000000-0000-0000-0000-000000000001" }
    resource_groups = {
      invalid = {
        creation_enabled     = false
        is_existing_resource = true
        name                 = "   "
        subscription_key     = "shared"
      }
    }
  }

  expect_failures = [var.resource_groups]
}

run "rejects_existing_resource_group_with_creation_enabled" {
  command = plan

  variables {
    subscriptions = { shared = "00000000-0000-0000-0000-000000000001" }
    resource_groups = {
      invalid = {
        is_existing_resource = true
        name                 = "shared"
        subscription_key     = "shared"
      }
    }
  }

  expect_failures = [var.resource_groups]
}

run "rejects_existing_resource_group_without_subscription_when_creation_disabled" {
  command = plan

  variables {
    enabled_resources = {}
    resource_groups = {
      invalid = {
        creation_enabled     = false
        is_existing_resource = true
        name                 = "shared"
        subscription_key     = "missing"
      }
    }
  }

  expect_failures = [var.resource_groups]
}

run "accepts_existing_resource_group_when_creation_disabled" {
  command = plan

  variables {
    enabled_resources = {}
    subscriptions     = { shared = "00000000-0000-0000-0000-000000000001" }
    resource_groups = {
      shared = {
        creation_enabled     = false
        is_existing_resource = true
        name                 = "shared"
        subscription_key     = "shared"
      }
    }
  }
}

run "requires_subscription_with_default_resource_group_gate" {
  command = plan

  variables {
    resource_groups = { missing_scope = {} }
  }

  expect_failures = [var.resource_groups]
}

run "requires_parent_with_default_virtual_network_gate" {
  command = plan

  variables {
    virtual_networks = { missing_scope = {} }
  }

  expect_failures = [var.virtual_networks]
}

run "requires_parent_with_default_subnet_gate" {
  command = plan

  variables {
    subnets = { missing_scope = {} }
  }

  expect_failures = [var.subnets]
}

run "requires_defined_zone_for_private_endpoint_preset" {
  command = plan

  variables {
    private_endpoints = { missing_scope = { resource_type = "storage_accounts", subresource_name = "blob", private_link_dns_zone_key = "missing" } }
  }

  expect_failures = [var.private_endpoints]
}

run "rejects_unsupported_private_endpoint_service" {
  command = plan

  variables {
    enabled_resources = {}
    private_endpoints = {
      invalid = {
        resource_type             = "resource_groups"
        subresource_name          = "blob"
        private_link_dns_zone_key = "missing"
      }
    }
  }

  expect_failures = [var.private_endpoints]
}

run "accepts_disabled_families_without_creation_fields" {
  command = plan

  variables {
    enabled_resources = {
      resource_groups   = false
      virtual_networks  = false
      subnets           = false
      private_endpoints = false
    }
    resource_groups  = { disabled = {} }
    virtual_networks = { disabled = {} }
    subnets          = { disabled = {} }
  }
}

run "rejects_missing_subnet_parent" {
  command = plan

  variables {
    enabled_resources = { subnets = true }
    subnets = {
      invalid = {
        address_prefixes    = ["10.0.0.0/24"]
        virtual_network_key = "missing"
      }
    }
  }

  expect_failures = [var.subnets]
}

run "accepts_policy_managed_dns_for_a_new_endpoint" {
  command = plan

  variables {
    enabled_resources = { private_endpoints = true, storage_accounts = true }
    subscriptions     = { shared = "00000000-0000-0000-0000-000000000001" }
    resource_groups = {
      shared = {
        creation_enabled     = false
        is_existing_resource = true
        name                 = "shared"
        subscription_key     = "shared"
      }
    }
    virtual_networks = {
      shared = {
        creation_enabled     = false
        is_existing_resource = true
        name                 = "shared"
        resource_group_key   = "shared"
      }
    }
    subnets = {
      shared = {
        creation_enabled     = false
        is_existing_resource = true
        name                 = "shared"
        virtual_network_key  = "shared"
      }
    }
    storage_accounts = {
      shared = {
        resource_group_key = "shared"
        private_endpoints = {
          blob = { preset_key = "workload", subnet_key = "shared", private_dns_zone_group_manage = false }
        }
      }
    }
    private_link_dns_zones = {
      blob = { creation_enabled = false, is_existing_resource = true, name = "privatelink.blob.core.windows.net", resource_group_key = "shared" }
    }
    private_endpoints = {
      workload = {
        resource_type             = "storage_accounts"
        subresource_name          = "blob"
        private_link_dns_zone_key = "blob"
      }
    }
  }
}

run "rejects_incompatible_private_endpoint_subresource" {
  command = plan

  variables {
    enabled_resources = {}
    private_endpoints = {
      invalid = {
        resource_type             = "key_vaults"
        subresource_name          = "blob"
        private_link_dns_zone_key = "missing"
      }
    }
  }

  expect_failures = [var.private_endpoints]
}

run "accepts_empty_nic_pools_and_explicit_address_pools" {
  command = plan

  variables {
    enabled_resources = {}
    load_balancers = {
      workload = {
        backend_pools = {
          compute  = {}
          external = { membership_mode = "Ip", ip_addresses = ["10.0.0.4"] }
        }
      }
    }
    application_gateways = {
      workload = {
        backend_pools = {
          compute = {}
          external = {
            membership_mode = "Address"
            ip_addresses    = ["10.0.0.5"]
            fqdns           = ["backend.example.com"]
          }
        }
      }
    }
  }
}

run "rejects_competing_load_balancer_nic_and_address_ownership" {
  command = plan

  variables {
    enabled_resources = {}
    load_balancers = {
      invalid = {
        backend_pools = { compute = { ip_addresses = ["10.0.0.4"] } }
      }
    }
  }

  expect_failures = [var.load_balancers]
}

run "rejects_competing_gateway_nic_and_address_ownership" {
  command = plan
  variables {
    enabled_resources = {}
    application_gateways = {
      invalid = { backend_pools = { compute = { fqdns = ["backend.example.com"] } } }
    }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_duplicate_enabled_site_priorities" {
  command = plan

  variables {
    enabled_resources = {}
    application_gateways = {
      invalid = {
        hosted_sites = {
          first = {
            backend_pool_key = "compute"
            certificate_key  = "wildcard"
            custom_domain    = "first.example.com"
            priority         = 100
          }
          second = {
            backend_pool_key = "compute"
            certificate_key  = "wildcard"
            custom_domain    = "second.example.com"
            priority         = 100
          }
        }
      }
    }
  }

  expect_failures = [var.application_gateways]
}

run "rejects_reserved_naming_token_override" {
  command = plan

  variables {
    naming_context = { resource_key = "unstable" }
  }

  expect_failures = [var.naming_context]
}
