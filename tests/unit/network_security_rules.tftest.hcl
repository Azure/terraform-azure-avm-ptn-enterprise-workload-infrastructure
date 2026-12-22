mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = {
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
    }
  }
}

mock_provider "random" {}

variables {
  enable_telemetry  = false
  location          = "eastus2"
  enabled_resources = {}
}

run "accepts_reusable_unordered_relational_rules" {
  command = plan

  variables {
    network_ports          = { https = "443", ephemeral = "49152-65535" }
    network_address_spaces = { internet = "Internet" }
    application_security_groups = {
      web = {}
      api = {}
    }
    virtual_networks = { workload = {} }
    subnets          = { api = { virtual_network_key = "workload" } }
    network_security_rules = {
      web_to_api = {
        priority   = 100
        protocol   = "Tcp"
        port_names = ["https"]
        allow = {
          in = {
            from = { vm_set = { name = "web" }, port_names = ["ephemeral"] }
            to   = { vm_set = { name = "api" } }
          }
        }
      }
      allow_internal = {
        priority = 100
        allow = {
          out = {
            from = { subnet = { network_name = "workload", subnet_name = "api" } }
            to   = { network = { name = "workload" } }
          }
        }
      }
      deny_other_ingress = { priority = 200, deny = { in = {} } }
      deny_internet      = { priority = 200, deny = { out = { to = { address_space = "internet" } } } }
    }
    network_security_groups = {
      primary = { security_rules = ["web_to_api", "allow_internal", "deny_other_ingress", "deny_internet"] }
      replica = { security_rules = ["web_to_api", "deny_other_ingress"] }
    }
  }
}

run "rejects_conflicting_rule_directions" {
  command = plan

  variables {
    network_security_rules = {
      ambiguous = { priority = 100, allow = { in = {} }, deny = { out = {} } }
    }
  }

  expect_failures = [var.network_security_rules]
}

run "rejects_undefined_source_port_alias" {
  command = plan

  variables {
    network_security_rules = {
      invalid = { priority = 100, allow = { out = { from = { port_names = ["missing"] } } } }
    }
  }

  expect_failures = [var.network_security_rules]
}

run "rejects_competing_endpoint_selectors" {
  command = plan

  variables {
    application_security_groups = { api = {} }
    network_address_spaces      = { internal = "10.0.0.0/8" }
    network_security_rules = {
      invalid = { priority = 100, deny = { in = { to = { address_space = "internal", vm_set = { name = "api" } } } } }
    }
  }

  expect_failures = [var.network_security_rules]
}

run "rejects_unknown_nsg_rule_key" {
  command = plan

  variables {
    network_security_groups = {
      api = { security_rules = ["missing"] }
    }
  }

  expect_failures = [var.network_security_groups]
}

run "rejects_duplicate_direction_priorities" {
  command = plan
  variables {
    network_security_rules = {
      first  = { priority = 100, allow = { in = {} } }
      second = { priority = 100, deny = { in = {} } }
    }
    network_security_groups = { workload = { security_rules = ["first", "second"] } }
  }
  expect_failures = [var.network_security_groups]
}

run "rejects_out_of_range_priority" {
  command = plan
  variables {
    network_security_rules = { invalid = { priority = 99, allow = { in = {} } } }
  }
  expect_failures = [var.network_security_rules]
}
