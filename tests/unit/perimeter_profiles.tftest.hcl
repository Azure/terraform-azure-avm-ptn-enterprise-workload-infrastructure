mock_provider "azapi" {}
mock_provider "random" {}

variables {
  enable_telemetry = false
  location         = "eastus2"
  subscriptions    = { shared = "00000000-0000-0000-0000-000000000001" }
  resource_groups = {
    shared = { creation_enabled = false, is_existing_resource = true, name = "shared", subscription_key = "shared" }
  }
  network_security_perimeters = { workload = { resource_group_key = "shared" } }
  network_security_perimeter_access_rules = {
    corporate = { direction = "Inbound", address_prefixes = ["203.0.113.0/24"] }
    trusted   = { direction = "Inbound", subscription_keys = ["shared"] }
    outbound  = { direction = "Outbound", fully_qualified_domain_names = ["example.com"] }
  }
  network_security_perimeter_profiles = {
    workload = { network_security_perimeter_key = "workload", access_rule_keys = ["corporate", "trusted", "outbound"] }
  }
}

run "paas_services_opt_in_to_reusable_enforced_profile" {
  command = plan
  variables {
    storage_accounts = {
      workload = { resource_group_key = "shared", public_network_access = "SecuredByPerimeter", network_security_perimeter = { profile_key = "workload" } }
    }
    key_vaults = {
      workload = { resource_group_key = "shared", public_network_access = "SecuredByPerimeter", network_security_perimeter = { profile_key = "workload" } }
    }
  }
}

run "rejects_service_profile_without_perimeter_public_access_mode" {
  command = plan
  variables {
    storage_accounts = { invalid = { resource_group_key = "shared", network_security_perimeter = { profile_key = "workload" } } }
  }
  expect_failures = [var.storage_accounts]
}

run "rejects_outbound_ip_rule" {
  command = plan
  variables {
    network_security_perimeter_access_rules = { invalid = { direction = "Outbound", address_prefixes = ["203.0.113.0/24"] } }
    network_security_perimeter_profiles     = {}
  }
  expect_failures = [var.network_security_perimeter_access_rules]
}

run "rejects_mixed_inbound_rule_categories" {
  command = plan
  variables {
    network_security_perimeter_access_rules = { invalid = { direction = "Inbound", address_prefixes = ["203.0.113.0/24"], subscription_keys = ["shared"] } }
    network_security_perimeter_profiles     = {}
  }
  expect_failures = [var.network_security_perimeter_access_rules]
}

run "rejects_new_profile_under_unmanaged_perimeter" {
  command = plan
  variables {
    network_security_perimeters = {
      workload = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" }
    }
  }
  expect_failures = [var.network_security_perimeter_profiles]
}

run "existing_profile_can_be_referenced_without_writes" {
  command = plan
  variables {
    network_security_perimeters = {
      workload = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" }
    }
    network_security_perimeter_profiles = {
      workload = { creation_enabled = false, is_existing_resource = true, name = "existing", network_security_perimeter_key = "workload" }
    }
  }
}

run "rejects_association_under_unmanaged_perimeter" {
  command = plan
  variables {
    network_security_perimeters = {
      workload = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" }
    }
    network_security_perimeter_profiles = {
      workload = { creation_enabled = false, is_existing_resource = true, name = "existing", network_security_perimeter_key = "workload" }
    }
    key_vaults = {
      invalid = { resource_group_key = "shared", public_network_access = "SecuredByPerimeter", network_security_perimeter = { profile_key = "workload" } }
    }
  }
  expect_failures = [var.key_vaults]
}

run "rejects_nsp_opt_in_on_unmanaged_service" {
  command = plan
  variables {
    storage_accounts = {
      invalid = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared", public_network_access = "SecuredByPerimeter", network_security_perimeter = { profile_key = "workload" } }
    }
  }
  expect_failures = [var.storage_accounts]
}
