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
  subscriptions    = { shared = "00000000-0000-0000-0000-000000000001" }
  resource_groups = {
    shared = {
      creation_enabled     = false
      is_existing_resource = true
      name                 = "existing"
      subscription_key     = "shared"
    }
  }
  application_gateways              = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  application_security_groups       = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  capacity_reservation_groups       = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  key_vaults                        = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  load_balancers                    = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  maintenance_configurations        = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  managed_identities                = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  nat_gateways                      = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  network_security_groups           = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  network_security_perimeters       = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  private_dns_zones                 = { shared = { creation_enabled = false, is_existing_resource = true, name = "example.internal", resource_group_key = "shared" } }
  private_link_dns_zones            = { shared = { creation_enabled = false, is_existing_resource = true, name = "privatelink.blob.core.windows.net", resource_group_key = "shared" } }
  public_ip_addresses               = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  route_tables                      = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  storage_accounts                  = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  subnets                           = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", virtual_network_key = "shared" } }
  virtual_machine_scale_sets        = { shared = { resource_group_key = "shared" } }
  virtual_machines                  = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  virtual_networks                  = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  web_application_firewall_policies = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
}

run "accepts_existing_resources_with_default_family_gates" {
  command = plan
}

run "accepts_existing_resources_with_all_creation_disabled" {
  command = plan

  variables {
    enabled_resources = {}
  }
}

run "accepts_creation_with_parent_keys_and_name_fallback" {
  command = plan

  variables {
    application_gateways              = { shared = { resource_group_key = "shared" } }
    application_security_groups       = { shared = { resource_group_key = "shared" } }
    capacity_reservation_groups       = { shared = { resource_group_key = "shared" } }
    key_vaults                        = { shared = { resource_group_key = "shared" } }
    load_balancers                    = { shared = { resource_group_key = "shared" } }
    maintenance_configurations        = { shared = { resource_group_key = "shared" } }
    managed_identities                = { shared = { resource_group_key = "shared" } }
    nat_gateways                      = { shared = { resource_group_key = "shared" } }
    network_security_groups           = { shared = { resource_group_key = "shared" } }
    network_security_perimeters       = { shared = { resource_group_key = "shared" } }
    private_dns_zones                 = { shared = { resource_group_key = "shared" } }
    private_link_dns_zones            = { shared = { resource_group_key = "shared" } }
    public_ip_addresses               = { shared = { resource_group_key = "shared" } }
    route_tables                      = { shared = { resource_group_key = "shared" } }
    storage_accounts                  = { shared = { resource_group_key = "shared" } }
    subnets                           = { shared = { virtual_network_key = "shared", address_prefixes = ["10.0.0.0/24"] } }
    virtual_machine_scale_sets        = { shared = { resource_group_key = "shared" } }
    virtual_machines                  = { shared = { resource_group_key = "shared" } }
    virtual_networks                  = { shared = { resource_group_key = "shared", address_space = ["10.0.0.0/16"] } }
    web_application_firewall_policies = { shared = { resource_group_key = "shared" } }
  }
}

run "accepts_individually_disabled_resources_without_identity" {
  command = plan

  variables {
    resource_groups                   = {}
    application_gateways              = { disabled = { creation_enabled = false } }
    application_security_groups       = { disabled = { creation_enabled = false } }
    capacity_reservation_groups       = { disabled = { creation_enabled = false } }
    key_vaults                        = { disabled = { creation_enabled = false } }
    load_balancers                    = { disabled = { creation_enabled = false } }
    maintenance_configurations        = { disabled = { creation_enabled = false } }
    managed_identities                = { disabled = { creation_enabled = false } }
    nat_gateways                      = { disabled = { creation_enabled = false } }
    network_security_groups           = { disabled = { creation_enabled = false } }
    network_security_perimeters       = { disabled = { creation_enabled = false } }
    private_dns_zones                 = { disabled = { creation_enabled = false } }
    private_link_dns_zones            = { disabled = { creation_enabled = false } }
    public_ip_addresses               = { disabled = { creation_enabled = false } }
    route_tables                      = { disabled = { creation_enabled = false } }
    storage_accounts                  = { disabled = { creation_enabled = false } }
    subnets                           = { disabled = { creation_enabled = false } }
    virtual_machine_scale_sets        = { disabled = { creation_enabled = false } }
    virtual_machines                  = { disabled = { creation_enabled = false } }
    virtual_networks                  = { disabled = { creation_enabled = false } }
    web_application_firewall_policies = { disabled = { creation_enabled = false } }
  }
}

run "accepts_family_disabled_resources_without_identity" {
  command = plan

  variables {
    enabled_resources                 = {}
    resource_groups                   = {}
    application_gateways              = { disabled = {} }
    application_security_groups       = { disabled = {} }
    capacity_reservation_groups       = { disabled = {} }
    key_vaults                        = { disabled = {} }
    load_balancers                    = { disabled = {} }
    maintenance_configurations        = { disabled = {} }
    managed_identities                = { disabled = {} }
    nat_gateways                      = { disabled = {} }
    network_security_groups           = { disabled = {} }
    network_security_perimeters       = { disabled = {} }
    private_dns_zones                 = { disabled = {} }
    private_link_dns_zones            = { disabled = {} }
    public_ip_addresses               = { disabled = {} }
    route_tables                      = { disabled = {} }
    storage_accounts                  = { disabled = {} }
    subnets                           = { disabled = {} }
    virtual_machine_scale_sets        = { disabled = {} }
    virtual_machines                  = { disabled = {} }
    virtual_networks                  = { disabled = {} }
    web_application_firewall_policies = { disabled = {} }
  }
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_application_gateways" {
  command = plan
  variables {
    enabled_resources    = {}
    application_gateways = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_application_security_groups" {
  command = plan
  variables {
    enabled_resources           = {}
    application_security_groups = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.application_security_groups]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_capacity_reservation_groups" {
  command = plan
  variables {
    enabled_resources           = {}
    capacity_reservation_groups = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.capacity_reservation_groups]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_key_vaults" {
  command = plan
  variables {
    enabled_resources = {}
    key_vaults        = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.key_vaults]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_load_balancers" {
  command = plan
  variables {
    enabled_resources = {}
    load_balancers    = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.load_balancers]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_maintenance_configurations" {
  command = plan
  variables {
    enabled_resources          = {}
    maintenance_configurations = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.maintenance_configurations]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_managed_identities" {
  command = plan
  variables {
    enabled_resources  = {}
    managed_identities = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.managed_identities]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_nat_gateways" {
  command = plan
  variables {
    enabled_resources = {}
    nat_gateways      = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.nat_gateways]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_network_security_perimeters" {
  command = plan
  variables {
    enabled_resources           = {}
    network_security_perimeters = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.network_security_perimeters]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_private_dns_zones" {
  command = plan
  variables {
    enabled_resources = {}
    private_dns_zones = { shared = { is_existing_resource = true, name = "example.internal", resource_group_key = "shared" } }
  }
  expect_failures = [var.private_dns_zones]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_public_ip_addresses" {
  command = plan
  variables {
    enabled_resources   = {}
    public_ip_addresses = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.public_ip_addresses]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_route_tables" {
  command = plan
  variables {
    enabled_resources = {}
    route_tables      = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.route_tables]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_storage_accounts" {
  command = plan
  variables {
    enabled_resources = {}
    storage_accounts  = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.storage_accounts]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_virtual_machine_scale_sets" {
  command = plan
  variables {
    enabled_resources          = {}
    virtual_machine_scale_sets = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.virtual_machine_scale_sets]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_virtual_machines" {
  command = plan
  variables {
    enabled_resources = {}
    virtual_machines  = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.virtual_machines]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_virtual_networks" {
  command = plan
  variables {
    enabled_resources = {}
    virtual_networks  = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.virtual_networks]
}

run "rejects_conflicting_flags_for_group_scoped_catalogs_web_application_firewall_policies" {
  command = plan
  variables {
    enabled_resources                 = {}
    web_application_firewall_policies = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }
  expect_failures = [var.web_application_firewall_policies]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_application_gateways" {
  command = plan
  variables {
    enabled_resources    = {}
    application_gateways = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_application_security_groups" {
  command = plan
  variables {
    enabled_resources           = {}
    application_security_groups = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.application_security_groups]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_capacity_reservation_groups" {
  command = plan
  variables {
    enabled_resources           = {}
    capacity_reservation_groups = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.capacity_reservation_groups]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_key_vaults" {
  command = plan
  variables {
    enabled_resources = {}
    key_vaults        = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.key_vaults]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_load_balancers" {
  command = plan
  variables {
    enabled_resources = {}
    load_balancers    = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.load_balancers]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_maintenance_configurations" {
  command = plan
  variables {
    enabled_resources          = {}
    maintenance_configurations = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.maintenance_configurations]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_managed_identities" {
  command = plan
  variables {
    enabled_resources  = {}
    managed_identities = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.managed_identities]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_nat_gateways" {
  command = plan
  variables {
    enabled_resources = {}
    nat_gateways      = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.nat_gateways]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_network_security_perimeters" {
  command = plan
  variables {
    enabled_resources           = {}
    network_security_perimeters = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.network_security_perimeters]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_private_dns_zones" {
  command = plan
  variables {
    enabled_resources = {}
    private_dns_zones = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.private_dns_zones]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_public_ip_addresses" {
  command = plan
  variables {
    enabled_resources   = {}
    public_ip_addresses = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.public_ip_addresses]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_route_tables" {
  command = plan
  variables {
    enabled_resources = {}
    route_tables      = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.route_tables]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_storage_accounts" {
  command = plan
  variables {
    enabled_resources = {}
    storage_accounts  = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.storage_accounts]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_virtual_machine_scale_sets" {
  command = plan
  variables {
    enabled_resources          = {}
    virtual_machine_scale_sets = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.virtual_machine_scale_sets]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_virtual_machines" {
  command = plan
  variables {
    enabled_resources = {}
    virtual_machines  = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.virtual_machines]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_virtual_networks" {
  command = plan
  variables {
    enabled_resources = {}
    virtual_networks  = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.virtual_networks]
}

run "rejects_existing_group_scoped_resources_without_explicit_names_web_application_firewall_policies" {
  command = plan
  variables {
    enabled_resources                 = {}
    web_application_firewall_policies = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }
  expect_failures = [var.web_application_firewall_policies]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_application_gateways" {
  command = plan
  variables {
    enabled_resources    = {}
    application_gateways = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_application_security_groups" {
  command = plan
  variables {
    enabled_resources           = {}
    application_security_groups = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.application_security_groups]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_capacity_reservation_groups" {
  command = plan
  variables {
    enabled_resources           = {}
    capacity_reservation_groups = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.capacity_reservation_groups]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_key_vaults" {
  command = plan
  variables {
    enabled_resources = {}
    key_vaults        = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.key_vaults]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_load_balancers" {
  command = plan
  variables {
    enabled_resources = {}
    load_balancers    = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.load_balancers]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_maintenance_configurations" {
  command = plan
  variables {
    enabled_resources          = {}
    maintenance_configurations = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.maintenance_configurations]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_managed_identities" {
  command = plan
  variables {
    enabled_resources  = {}
    managed_identities = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.managed_identities]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_nat_gateways" {
  command = plan
  variables {
    enabled_resources = {}
    nat_gateways      = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.nat_gateways]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_network_security_perimeters" {
  command = plan
  variables {
    enabled_resources           = {}
    network_security_perimeters = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.network_security_perimeters]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_private_dns_zones" {
  command = plan
  variables {
    enabled_resources = {}
    private_dns_zones = { shared = { creation_enabled = false, is_existing_resource = true, name = "example.internal", resource_group_key = "missing" } }
  }
  expect_failures = [var.private_dns_zones]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_public_ip_addresses" {
  command = plan
  variables {
    enabled_resources   = {}
    public_ip_addresses = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.public_ip_addresses]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_route_tables" {
  command = plan
  variables {
    enabled_resources = {}
    route_tables      = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.route_tables]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_storage_accounts" {
  command = plan
  variables {
    enabled_resources = {}
    storage_accounts  = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.storage_accounts]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_virtual_machine_scale_sets" {
  command = plan
  variables {
    enabled_resources          = {}
    virtual_machine_scale_sets = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.virtual_machine_scale_sets]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_virtual_machines" {
  command = plan
  variables {
    enabled_resources = {}
    virtual_machines  = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.virtual_machines]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_virtual_networks" {
  command = plan
  variables {
    enabled_resources = {}
    virtual_networks  = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.virtual_networks]
}

run "rejects_existing_group_scoped_resources_without_parent_keys_web_application_firewall_policies" {
  command = plan
  variables {
    enabled_resources                 = {}
    web_application_firewall_policies = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }
  expect_failures = [var.web_application_firewall_policies]
}

run "rejects_creation_without_resource_group_keys_application_gateways" {
  command = plan
  variables {
    application_gateways = { shared = {} }
  }
  expect_failures = [var.application_gateways]
}

run "rejects_creation_without_resource_group_keys_application_security_groups" {
  command = plan
  variables {
    application_security_groups = { shared = {} }
  }
  expect_failures = [var.application_security_groups]
}

run "rejects_creation_without_resource_group_keys_capacity_reservation_groups" {
  command = plan
  variables {
    capacity_reservation_groups = { shared = {} }
  }
  expect_failures = [var.capacity_reservation_groups]
}

run "rejects_creation_without_resource_group_keys_key_vaults" {
  command = plan
  variables {
    key_vaults = { shared = {} }
  }
  expect_failures = [var.key_vaults]
}

run "rejects_creation_without_resource_group_keys_load_balancers" {
  command = plan
  variables {
    load_balancers = { shared = {} }
  }
  expect_failures = [var.load_balancers]
}

run "rejects_creation_without_resource_group_keys_maintenance_configurations" {
  command = plan
  variables {
    maintenance_configurations = { shared = {} }
  }
  expect_failures = [var.maintenance_configurations]
}

run "rejects_creation_without_resource_group_keys_managed_identities" {
  command = plan
  variables {
    managed_identities = { shared = {} }
  }
  expect_failures = [var.managed_identities]
}

run "rejects_creation_without_resource_group_keys_nat_gateways" {
  command = plan
  variables {
    nat_gateways = { shared = {} }
  }
  expect_failures = [var.nat_gateways]
}

run "rejects_creation_without_resource_group_keys_network_security_perimeters" {
  command = plan
  variables {
    network_security_perimeters = { shared = {} }
  }
  expect_failures = [var.network_security_perimeters]
}

run "rejects_creation_without_resource_group_keys_private_dns_zones" {
  command = plan
  variables {
    private_dns_zones = { shared = {} }
  }
  expect_failures = [var.private_dns_zones]
}

run "rejects_creation_without_resource_group_keys_public_ip_addresses" {
  command = plan
  variables {
    public_ip_addresses = { shared = {} }
  }
  expect_failures = [var.public_ip_addresses]
}

run "rejects_creation_without_resource_group_keys_route_tables" {
  command = plan
  variables {
    route_tables = { shared = {} }
  }
  expect_failures = [var.route_tables]
}

run "rejects_creation_without_resource_group_keys_storage_accounts" {
  command = plan
  variables {
    storage_accounts = { shared = {} }
  }
  expect_failures = [var.storage_accounts]
}

run "rejects_creation_without_resource_group_keys_virtual_machine_scale_sets" {
  command = plan
  variables {
    virtual_machine_scale_sets = { shared = {} }
  }
  expect_failures = [var.virtual_machine_scale_sets]
}

run "rejects_creation_without_resource_group_keys_virtual_machines" {
  command = plan
  variables {
    virtual_machines = { shared = {} }
  }
  expect_failures = [var.virtual_machines]
}

run "rejects_creation_without_resource_group_keys_virtual_networks" {
  command = plan
  variables {
    virtual_networks = { shared = {} }
  }
  expect_failures = [var.virtual_networks]
}

run "rejects_creation_without_resource_group_keys_web_application_firewall_policies" {
  command = plan
  variables {
    web_application_firewall_policies = { shared = {} }
  }
  expect_failures = [var.web_application_firewall_policies]
}

run "rejects_existing_nsg_with_creation_enabled" {
  command = plan

  variables {
    enabled_resources       = {}
    network_security_groups = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }

  expect_failures = [var.network_security_groups]
}

run "rejects_existing_nsg_without_explicit_name" {
  command = plan

  variables {
    enabled_resources       = {}
    network_security_groups = { shared = { creation_enabled = false, is_existing_resource = true, resource_group_key = "shared" } }
  }

  expect_failures = [var.network_security_groups]
}

run "rejects_existing_nsg_without_parent" {
  command = plan

  variables {
    enabled_resources       = {}
    network_security_groups = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }

  expect_failures = [var.network_security_groups]
}

run "rejects_nsg_creation_without_parent" {
  command = plan

  variables {
    network_security_groups = { shared = {} }
  }

  expect_failures = [var.network_security_groups]
}

run "rejects_existing_subnet_with_creation_enabled" {
  command = plan

  variables {
    subnets = { shared = { is_existing_resource = true, name = "existing", virtual_network_key = "shared" } }
  }

  expect_failures = [var.subnets]
}

run "rejects_existing_subnet_without_explicit_name" {
  command = plan

  variables {
    enabled_resources = {}
    subnets           = { shared = { creation_enabled = false, is_existing_resource = true, name = " ", virtual_network_key = "shared" } }
  }

  expect_failures = [var.subnets]
}

run "rejects_existing_subnet_without_actual_parent" {
  command = plan

  variables {
    enabled_resources = {}
    subnets           = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", virtual_network_key = "missing" } }
  }

  expect_failures = [var.subnets]
}

run "rejects_existing_private_link_zone_with_creation_enabled" {
  command = plan

  variables {
    private_link_dns_zones = { shared = { is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
  }

  expect_failures = [var.private_link_dns_zones]
}

run "rejects_existing_private_link_zone_without_explicit_name" {
  command = plan

  variables {
    enabled_resources      = {}
    private_link_dns_zones = { shared = { creation_enabled = false, is_existing_resource = true, name = " ", resource_group_key = "shared" } }
  }

  expect_failures = [var.private_link_dns_zones]
}

run "rejects_existing_private_link_zone_without_parent" {
  command = plan

  variables {
    enabled_resources      = {}
    private_link_dns_zones = { shared = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "missing" } }
  }

  expect_failures = [var.private_link_dns_zones]
}
