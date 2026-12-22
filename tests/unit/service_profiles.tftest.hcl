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
  application_security_groups = {
    shared = { creation_enabled = false, is_existing_resource = true, name = "shared", resource_group_key = "shared" }
  }
  managed_identities = {
    shared = { creation_enabled = false, is_existing_resource = true, name = "shared", resource_group_key = "shared" }
  }
  private_link_dns_zones = {
    blob  = { creation_enabled = false, is_existing_resource = true, name = "privatelink.blob.core.windows.net", resource_group_key = "shared" }
    vault = { creation_enabled = false, is_existing_resource = true, name = "privatelink.vaultcore.azure.net", resource_group_key = "shared" }
  }
  private_endpoints = {
    blob  = { resource_type = "storage_accounts", subresource_name = "blob", private_link_dns_zone_key = "blob" }
    vault = { resource_type = "key_vaults", subresource_name = "vault", private_link_dns_zone_key = "vault" }
  }
  storage_accounts = {
    first  = { resource_group_key = "shared" }
    second = { resource_group_key = "shared" }
  }
}

run "accepts_storage_children_fanned_out_to_accounts" {
  command = plan
  variables {
    storage_containers  = { documents = { storage_account_keys = ["first", "second"] } }
    storage_tables      = { AuditEvents = { storage_account_keys = ["first", "second"] } }
    storage_queues      = { work-items = { storage_account_keys = ["first", "second"] } }
    storage_file_shares = { content = { storage_account_keys = ["first", "second"], access_tier = "Hot" } }
  }
}

run "accepts_provisioned_v2_nfs_and_hdd_smb" {
  command = plan
  variables {
    azure_files_authentication = { entra = {} }
    storage_accounts = {
      ssd = { resource_group_key = "shared", account_kind = "FileStorage", account_tier = "Premium", file_share_billing_model = "provisioned_v2" }
      hdd = { resource_group_key = "shared", account_kind = "FileStorage", account_tier = "Standard", file_share_billing_model = "provisioned_v2", azure_files_authentication_key = "entra" }
    }
    storage_file_shares = {
      linux   = { storage_account_keys = ["ssd"], enabled_protocol = "NFS", provisioned_iops = 3000, provisioned_throughput_mibps = 100 }
      windows = { storage_account_keys = ["hdd"] }
    }
  }
}

run "accepts_complete_ad_identity_profile" {
  command = plan
  variables {
    active_directory_configurations = {
      shared = {
        domain_guid         = "00000000-0000-0000-0000-000000000002"
        domain_name         = "ad.example.com"
        domain_sid          = "S-1-5-21-1-2-3"
        forest_name         = "ad.example.com"
        netbios_domain_name = "EXAMPLE"
      }
    }
    azure_files_authentication = {
      domain = {
        directory_type       = "AD"
        active_directory_key = "shared"
        storage_sid          = "S-1-5-21-1-2-3-1000"
      }
    }
    storage_accounts = { files = { resource_group_key = "shared", azure_files_authentication_key = "domain" } }
  }
}

run "rejects_unknown_storage_parent" {
  command = plan
  variables {
    storage_containers = { documents = { storage_account_keys = ["missing"] } }
  }
  expect_failures = [var.storage_containers]
}

run "rejects_duplicate_fanout_child_names" {
  command = plan
  variables {
    storage_containers = {
      first  = { name = "documents", storage_account_keys = ["first"] }
      second = { name = "documents", storage_account_keys = ["first", "second"] }
    }
  }
  expect_failures = [var.storage_containers]
}

run "rejects_tables_on_blob_only_account" {
  command = plan
  variables {
    storage_accounts = { blob = { resource_group_key = "shared", account_kind = "BlockBlobStorage", account_tier = "Premium" } }
    storage_tables   = { Events = { storage_account_keys = ["blob"] } }
  }
  expect_failures = [var.storage_tables]
}

run "rejects_invalid_queue_name" {
  command = plan
  variables {
    storage_queues = { invalid = { name = "Bad--Queue", storage_account_keys = ["first"] } }
  }
  expect_failures = [var.storage_queues]
}

run "rejects_nfs_on_general_purpose_account" {
  command = plan
  variables {
    storage_file_shares = { linux = { storage_account_keys = ["first"], enabled_protocol = "NFS" } }
  }
  expect_failures = [var.storage_file_shares]
}

run "rejects_files_billing_account_mismatch" {
  command = plan
  variables {
    storage_accounts = { invalid = { resource_group_key = "shared", account_kind = "FileStorage" } }
  }
  expect_failures = [var.storage_accounts]
}

run "rejects_incomplete_ad_identity_profile" {
  command = plan
  variables {
    azure_files_authentication = { invalid = { directory_type = "AD" } }
  }
  expect_failures = [var.azure_files_authentication]
}

run "rejects_unknown_files_authentication_profile" {
  command = plan
  variables {
    storage_accounts = { invalid = { resource_group_key = "shared", azure_files_authentication_key = "missing" } }
  }
  expect_failures = [var.storage_accounts]
}

run "accepts_role_entity_maps_on_supported_services" {
  command = plan
  variables {
    storage_accounts = {
      owned = {
        resource_group_key = "shared"
        role_assignments = {
          readers = {
            role_definition_id_or_name = "Storage Blob Data Reader"
            entities = {
              group       = { security_group_object_id = "00000000-0000-0000-0000-000000000002" }
              application = { managed_identity_key = "shared" }
            }
          }
        }
      }
    }
    key_vaults = {
      owned = { resource_group_key = "shared", role_assignments = { readers = { role_definition_id_or_name = "Key Vault Reader", entities = { application = { managed_identity_key = "shared" } } } } }
    }
    virtual_machines = {
      owned = { resource_group_key = "shared", role_assignments = { readers = { role_definition_id_or_name = "Reader", entities = { application = { managed_identity_key = "shared" } } } } }
    }
    managed_identities = {
      shared = { resource_group_key = "shared", role_assignments = { readers = { role_definition_id_or_name = "Reader", entities = { self = { managed_identity_key = "shared" } } } } }
    }
  }
}

run "rejects_unknown_rbac_identity" {
  command = plan
  variables {
    key_vaults = { invalid = { resource_group_key = "shared", role_assignments = { readers = { role_definition_id_or_name = "Reader", entities = { application = { managed_identity_key = "missing" } } } } } }
  }
  expect_failures = [var.key_vaults]
}

run "rejects_invalid_rbac_group_guid" {
  command = plan
  variables {
    virtual_machines = { invalid = { resource_group_key = "shared", role_assignments = { readers = { role_definition_id_or_name = "Reader", entities = { group = { security_group_object_id = "not-a-guid" } } } } } }
  }
  expect_failures = [var.virtual_machines]
}

run "rejects_competing_rbac_entity_selectors" {
  command = plan
  variables {
    storage_accounts = {
      invalid = { resource_group_key = "shared", role_assignments = { readers = { role_definition_id_or_name = "Reader", entities = { group = { security_group_object_id = "00000000-0000-0000-0000-000000000002", managed_identity_key = "shared" } } } } }
    }
  }
  expect_failures = [var.storage_accounts]
}

run "rejects_roles_on_existing_identity_scope" {
  command = plan
  variables {
    managed_identities = {
      shared = { creation_enabled = false, is_existing_resource = true, name = "shared", resource_group_key = "shared", role_assignments = { readers = { role_definition_id_or_name = "Reader", entities = { group = { security_group_object_id = "00000000-0000-0000-0000-000000000002" } } } } }
    }
  }
  expect_failures = [var.managed_identities]
}

run "rejects_null_rbac_entities" {
  command = plan
  variables {
    key_vaults = { invalid = { resource_group_key = "shared", role_assignments = { readers = { role_definition_id_or_name = "Reader", entities = null } } } }
  }
  expect_failures = [var.key_vaults]
}

run "accepts_service_endpoint_presets_and_asgs" {
  command = plan
  variables {
    storage_accounts = {
      owned = { resource_group_key = "shared", private_endpoints = { blob = { preset_key = "blob", subnet_key = "shared", application_security_group_keys = ["shared"] } } }
    }
    key_vaults = {
      owned = { resource_group_key = "shared", private_endpoints = { vault = { preset_key = "vault", subnet_key = "shared", application_security_group_keys = ["shared"] } } }
    }
  }
}

run "rejects_wrong_service_endpoint_preset" {
  command = plan
  variables {
    storage_accounts = { invalid = { resource_group_key = "shared", private_endpoints = { blob = { preset_key = "vault", subnet_key = "shared" } } } }
  }
  expect_failures = [var.storage_accounts]
}

run "rejects_unknown_endpoint_asg" {
  command = plan
  variables {
    key_vaults = { invalid = { resource_group_key = "shared", private_endpoints = { vault = { preset_key = "vault", subnet_key = "shared", application_security_group_keys = ["missing"] } } } }
  }
  expect_failures = [var.key_vaults]
}

run "rejects_disabled_endpoint_asg" {
  command = plan
  variables {
    application_security_groups = { disabled = { creation_enabled = false } }
    storage_accounts            = { invalid = { resource_group_key = "shared", private_endpoints = { blob = { preset_key = "blob", subnet_key = "shared", application_security_group_keys = ["disabled"] } } } }
  }
  expect_failures = [var.storage_accounts]
}

run "rejects_mutating_children_on_existing_storage" {
  command = plan
  variables {
    storage_accounts   = { existing = { creation_enabled = false, is_existing_resource = true, name = "existing", resource_group_key = "shared" } }
    storage_containers = { documents = { storage_account_keys = ["existing"] } }
  }
  expect_failures = [var.storage_containers]
}

run "rejects_private_link_zone_auto_registration" {
  command = plan
  variables {
    private_endpoints      = {}
    private_link_dns_zones = { invalid = { resource_group_key = "shared", virtual_network_links = { workload = { registration_enabled = true, virtual_network_key = "shared" } } } }
  }
  expect_failures = [var.private_link_dns_zones]
}

run "rejects_unavailable_managed_endpoint_zone" {
  command = plan
  variables {
    private_link_dns_zones = { blob = { creation_enabled = false }, vault = { creation_enabled = false } }
    storage_accounts       = { invalid = { resource_group_key = "shared", private_endpoints = { blob = { preset_key = "blob", subnet_key = "shared" } } } }
  }
  expect_failures = [var.storage_accounts]
}

run "accepts_full_configuration_with_all_creation_disabled" {
  command = plan
  variables {
    enabled_resources           = {}
    private_link_dns_zones      = { blob = { creation_enabled = false }, vault = { creation_enabled = false } }
    application_security_groups = { shared = { creation_enabled = false } }
    subnets                     = { shared = { creation_enabled = false } }
    managed_identities          = { shared = { creation_enabled = false } }
    storage_accounts = {
      owned = {
        private_endpoints = { blob = { preset_key = "blob", subnet_key = "shared", application_security_group_keys = ["shared"] } }
        role_assignments  = { readers = { role_definition_id_or_name = "Reader", entities = { app = { managed_identity_key = "shared" } } } }
      }
    }
  }
}

run "rejects_case_insensitive_duplicate_tables" {
  command = plan
  variables {
    storage_tables = {
      first  = { name = "Audit", storage_account_keys = ["first"] }
      second = { name = "audit", storage_account_keys = ["first"] }
    }
  }
  expect_failures = [var.storage_tables]
}

run "rejects_null_preset_service" {
  command = plan
  variables {
    private_endpoints = { invalid = { resource_type = null, subresource_name = "blob", private_link_dns_zone_key = "blob" } }
  }
  expect_failures = [var.private_endpoints]
}

run "rejects_null_storage_parent_keys_without_expression_errors" {
  command = plan
  variables {
    storage_containers  = { documents = { storage_account_keys = [null] } }
    storage_queues      = { messages = { storage_account_keys = [null] } }
    storage_tables      = { Events = { storage_account_keys = [null] } }
    storage_file_shares = { content = { storage_account_keys = [null] } }
  }
  expect_failures = [var.storage_containers, var.storage_queues, var.storage_tables, var.storage_file_shares]
}

run "disabled_child_family_does_not_require_parent_creation" {
  command = plan
  variables {
    enabled_resources  = { storage_accounts = true, storage_containers = false }
    storage_accounts   = { first = { creation_enabled = false } }
    storage_containers = { documents = { storage_account_keys = ["first"] } }
  }
}

run "enabled_child_family_requires_parent_creation" {
  command = plan
  variables {
    enabled_resources  = { storage_accounts = true, storage_containers = true }
    storage_accounts   = { first = { creation_enabled = false } }
    storage_containers = { documents = { storage_account_keys = ["first"] } }
  }
  expect_failures = [var.storage_containers]
}
