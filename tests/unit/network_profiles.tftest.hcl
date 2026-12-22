mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = { subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000" }
  }
}

mock_provider "random" {}

variables {
  enable_telemetry = false
  location         = "eastus2"
  subscriptions    = { shared = "00000000-0000-0000-0000-000000000001" }
  resource_groups = {
    shared = { creation_enabled = false, is_existing_resource = true, name = "shared", subscription_key = "shared" }
  }
  virtual_networks = {
    shared = { creation_enabled = false, is_existing_resource = true, name = "shared", resource_group_key = "shared" }
  }
  subnets = {
    shared = { creation_enabled = false, is_existing_resource = true, name = "shared", virtual_network_key = "shared" }
  }
}

run "accepts_ddos_delegation_and_shared_routes" {
  command = plan
  variables {
    virtual_networks = {
      shared = {
        resource_group_key               = "shared"
        address_space                    = ["10.0.0.0/16"]
        ddos_protection_plan_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/ddosProtectionPlans/shared"
      }
    }
    subnets = {
      shared = {
        virtual_network_key = "shared"
        address_prefixes    = ["10.0.0.0/24"]
        delegations         = { apps = { service_name = "Microsoft.Web/serverFarms" } }
      }
    }
    routes = {
      internet = { address_prefix = "0.0.0.0/0", next_hop_type = "Internet" }
      firewall = { address_prefix = "10.1.0.0/16", next_hop_type = "VirtualAppliance", next_hop_in_ip_address = "10.0.0.4" }
    }
    route_tables = {
      first  = { resource_group_key = "shared", routes = ["internet", "firewall"] }
      second = { resource_group_key = "shared", routes = ["firewall"] }
    }
    public_ip_addresses = {
      dedicated = { resource_group_key = "shared", ddos_protection_mode = "Enabled" }
      planned = {
        resource_group_key               = "shared"
        ddos_protection_mode             = "Enabled"
        ddos_protection_plan_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/ddosProtectionPlans/shared"
      }
    }
  }
}

run "rejects_wrong_ddos_plan_resource_type" {
  command = plan
  variables {
    public_ip_addresses = {
      invalid = { resource_group_key = "shared", ddos_protection_mode = "Enabled", ddos_protection_plan_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared" }
    }
  }
  expect_failures = [var.public_ip_addresses]
}

run "rejects_ddos_plan_without_enabled_mode" {
  command = plan
  variables {
    public_ip_addresses = {
      invalid = {
        resource_group_key               = "shared"
        ddos_protection_plan_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Network/ddosProtectionPlans/shared"
      }
    }
  }
  expect_failures = [var.public_ip_addresses]
}

run "rejects_empty_delegation_service" {
  command = plan
  variables {
    subnets = { invalid = { virtual_network_key = "shared", address_prefixes = ["10.0.0.0/24"], delegations = { invalid = { service_name = "" } } } }
  }
  expect_failures = [var.subnets]
}

run "rejects_unknown_route_key" {
  command = plan
  variables {
    route_tables = { invalid = { resource_group_key = "shared", routes = ["missing"] } }
  }
  expect_failures = [var.route_tables]
}

run "rejects_appliance_route_without_next_hop" {
  command = plan
  variables {
    routes = { invalid = { address_prefix = "0.0.0.0/0", next_hop_type = "VirtualAppliance" } }
  }
  expect_failures = [var.routes]
}

run "accepts_v2_nat_and_matching_public_ip" {
  command = plan
  variables {
    public_ip_addresses = { egress = { resource_group_key = "shared", sku = "StandardV2" } }
    nat_gateways        = { egress = { resource_group_key = "shared", sku = "StandardV2", public_ip_address_keys = ["egress"] } }
  }
}

run "rejects_nat_and_public_ip_sku_mismatch" {
  command = plan
  variables {
    public_ip_addresses = { egress = { resource_group_key = "shared" } }
    nat_gateways        = { egress = { resource_group_key = "shared", sku = "StandardV2", public_ip_address_keys = ["egress"] } }
  }
  expect_failures = [var.nat_gateways]
}

run "rejects_v2_ip_on_load_balancer" {
  command = plan
  variables {
    public_ip_addresses = { ingress = { resource_group_key = "shared", sku = "StandardV2" } }
    load_balancers      = { ingress = { resource_group_key = "shared", frontend_ip_configurations = { public = { public_ip_address_key = "ingress" } } } }
  }
  expect_failures = [var.load_balancers]
}

run "rejects_v2_ip_on_application_gateway" {
  command = plan
  variables {
    public_ip_addresses  = { ingress = { resource_group_key = "shared", sku = "StandardV2" } }
    application_gateways = { ingress = { resource_group_key = "shared", public_ip_address_key = "ingress" } }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_public_ip_reuse_across_services" {
  command = plan
  variables {
    public_ip_addresses = { shared = { resource_group_key = "shared" } }
    nat_gateways        = { egress = { resource_group_key = "shared", public_ip_address_keys = ["shared"] } }
    load_balancers      = { ingress = { resource_group_key = "shared", frontend_ip_configurations = { public = { public_ip_address_key = "shared" } } } }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_aliases_of_the_same_existing_public_ip" {
  command = plan
  variables {
    public_ip_addresses = {
      first  = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared", name = "shared" }
      second = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared", name = "SHARED" }
    }
    nat_gateways         = { egress = { resource_group_key = "shared", public_ip_address_keys = ["first"] } }
    application_gateways = { ingress = { resource_group_key = "shared", public_ip_address_key = "second" } }
  }
  expect_failures = [var.application_gateways]
}

run "ignores_disabled_consumers_for_public_ip_reservations" {
  command = plan
  variables {
    public_ip_addresses  = { shared = { resource_group_key = "shared" } }
    nat_gateways         = { disabled = { creation_enabled = false, public_ip_address_keys = ["shared"] } }
    application_gateways = { ingress = { resource_group_key = "shared", public_ip_address_key = "shared" } }
  }
}

run "accepts_shared_http_probe_and_both_listener_modes" {
  command = plan
  variables {
    health_probes = { web = { port = 443, protocol = "Https", request_path = "/health" } }
    load_balancers = {
      internal = {
        resource_group_key         = "shared"
        frontend_ip_configurations = { private = { subnet_key = "shared" } }
        backend_pools              = { web = {} }
        rules                      = { web = { backend_pool_key = "web", backend_port = 443, frontend_ip_configuration_key = "private", frontend_port = 443, protocol = "Tcp", health_probe_key = "web" } }
      }
    }
    public_ip_addresses = { ingress = { resource_group_key = "shared" } }
    application_gateways = {
      ingress = {
        resource_group_key    = "shared"
        subnet_key            = "shared"
        public_ip_address_key = "ingress"
        private_ip_address    = "10.0.0.5"
        listeners             = { private = { ingress_mode = "private" }, public = { ingress_mode = "public" } }
        backend_pools         = { web = {} }
        certificates          = { web = { key_vault_secret_id = "https://example.vault.azure.net/secrets/web" } }
        hosted_sites = {
          web = { backend_pool_key = "web", certificate_key = "web", custom_domain = "web.example.com", priority = 100, public_priority = 101, health_probe_key = "web", ingress_mode = "both" }
        }
      }
    }
  }
}

run "rejects_public_site_without_public_listener" {
  command = plan
  variables {
    application_gateways = {
      ingress = {
        resource_group_key = "shared"
        hosted_sites       = { web = { backend_pool_key = "web", certificate_key = "web", custom_domain = "web.example.com", priority = 100, ingress_mode = "public" } }
      }
    }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_private_listener_for_public_exposure" {
  command = plan
  variables {
    public_ip_addresses = { ingress = { resource_group_key = "shared" } }
    application_gateways = {
      ingress = {
        resource_group_key    = "shared"
        public_ip_address_key = "ingress"
        listeners             = { public = { ingress_mode = "private" } }
        hosted_sites          = { web = { backend_pool_key = "web", certificate_key = "web", custom_domain = "web.example.com", priority = 100, ingress_mode = "public" } }
      }
    }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_tcp_probe_for_application_gateway" {
  command = plan
  variables {
    health_probes = { tcp = { port = 443, protocol = "Tcp" } }
    application_gateways = {
      ingress = {
        creation_enabled = false
        hosted_sites     = { web = { backend_pool_key = "web", certificate_key = "web", custom_domain = "web.example.com", priority = 100, health_probe_key = "tcp" } }
      }
    }
  }
  expect_failures = [var.application_gateways]
}

run "accepts_reusable_maintenance_window" {
  command = plan
  variables {
    maintenance_windows = { overnight = { duration = "02:00", recur_every = "1Day", start_date_time = "2026-01-01 02:00", time_zone = "UTC" } }
    maintenance_configurations = {
      first  = { resource_group_key = "shared", window_key = "overnight" }
      second = { resource_group_key = "shared", window_key = "overnight" }
    }
  }
}

run "rejects_unknown_maintenance_window" {
  command = plan
  variables {
    maintenance_configurations = { invalid = { resource_group_key = "shared", window_key = "missing" } }
  }
  expect_failures = [var.maintenance_configurations]
}

run "rejects_maintenance_expiration_before_start" {
  command = plan
  variables {
    maintenance_windows = { invalid = { duration = "02:00", recur_every = "1Day", start_date_time = "2026-01-02 02:00", expiration_date_time = "2026-01-01 02:00", time_zone = "UTC" } }
  }
  expect_failures = [var.maintenance_windows]
}

run "accepts_os_image_window_longer_than_guest_limit" {
  command = plan
  variables {
    maintenance_windows        = { overnight = { duration = "05:00", recur_every = "1Day", start_date_time = "2026-01-01 02:00", time_zone = "UTC" } }
    maintenance_configurations = { images = { resource_group_key = "shared", maintenance_scope = "OSImage", window_key = "overnight" } }
  }
}

run "rejects_guest_window_longer_than_scope_limit" {
  command = plan
  variables {
    maintenance_windows        = { overnight = { duration = "05:00", recur_every = "1Day", start_date_time = "2026-01-01 02:00", time_zone = "UTC" } }
    maintenance_configurations = { guest = { resource_group_key = "shared", window_key = "overnight" } }
  }
  expect_failures = [var.maintenance_configurations]
}

run "rejects_reverse_http_status_range" {
  command = plan
  variables {
    health_probes = { invalid = { port = 443, protocol = "Https", request_path = "/health", status_codes = ["399-200"] } }
  }
  expect_failures = [var.health_probes]
}

run "rejects_null_probe_port" {
  command = plan
  variables {
    health_probes = { invalid = { port = null, protocol = "Tcp" } }
  }
  expect_failures = [var.health_probes]
}

run "rejects_unknown_load_balancer_health_probe" {
  command = plan
  variables {
    load_balancers = {
      invalid = {
        resource_group_key         = "shared"
        frontend_ip_configurations = { private = { subnet_key = "shared" } }
        backend_pools              = { web = {} }
        rules                      = { web = { backend_pool_key = "web", backend_port = 443, frontend_ip_configuration_key = "private", frontend_port = 443, protocol = "Tcp", health_probe_key = "missing" } }
      }
    }
  }
  expect_failures = [var.load_balancers]
}

run "rejects_nat_with_disabled_public_ip" {
  command = plan
  variables {
    public_ip_addresses = { disabled = { creation_enabled = false } }
    nat_gateways        = { egress = { resource_group_key = "shared", public_ip_address_keys = ["disabled"] } }
  }
  expect_failures = [var.nat_gateways]
}

run "existing_declared_association_reserves_public_ip" {
  command = plan
  variables {
    public_ip_addresses = { shared = { creation_enabled = false, is_existing_resource = true, name = "shared", resource_group_key = "shared" } }
    nat_gateways        = { egress = { resource_group_key = "shared", public_ip_address_keys = ["shared"] } }
    load_balancers = {
      existing = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared", frontend_ip_configurations = { public = { public_ip_address_key = "shared" } } }
    }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_both_ingress_without_second_rule_priority" {
  command = plan
  variables {
    public_ip_addresses = { ingress = { resource_group_key = "shared" } }
    application_gateways = {
      ingress = {
        resource_group_key    = "shared"
        subnet_key            = "shared"
        private_ip_address    = "10.0.0.5"
        public_ip_address_key = "ingress"
        listeners             = { private = { ingress_mode = "private" }, public = { ingress_mode = "public" } }
        hosted_sites          = { web = { backend_pool_key = "web", certificate_key = "web", custom_domain = "web.example.com", priority = 100, ingress_mode = "both" } }
      }
    }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_public_listener_with_unavailable_frontend" {
  command = plan
  variables {
    public_ip_addresses = { disabled = { creation_enabled = false } }
    application_gateways = {
      ingress = {
        resource_group_key    = "shared"
        subnet_key            = "shared"
        public_ip_address_key = "disabled"
        listeners             = { public = { ingress_mode = "public" } }
        backend_pools         = { web = {} }
        certificates          = { web = { key_vault_secret_id = "https://example.vault.azure.net/secrets/web" } }
        hosted_sites          = { web = { backend_pool_key = "web", certificate_key = "web", custom_domain = "web.example.com", priority = 100, ingress_mode = "public" } }
      }
    }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_private_listener_without_private_frontend_address" {
  command = plan
  variables {
    application_gateways = {
      ingress = {
        resource_group_key = "shared"
        subnet_key         = "shared"
        listeners          = { private = { ingress_mode = "private" } }
        backend_pools      = { web = {} }
        certificates       = { web = { key_vault_secret_id = "https://example.vault.azure.net/secrets/web" } }
        hosted_sites       = { web = { backend_pool_key = "web", certificate_key = "web", custom_domain = "web.example.com", priority = 100 } }
      }
    }
  }
  expect_failures = [var.application_gateways]
}
