mock_provider "azapi" {}
mock_provider "random" {}

variables {
  enable_telemetry = false
  location         = "eastus2"
  subscriptions    = { shared = "00000000-0000-0000-0000-000000000001" }
  resource_groups = {
    shared = { creation_enabled = false, is_existing_resource = true, name = "shared", subscription_key = "shared" }
  }
  key_vaults = {
    credentials = { creation_enabled = false, is_existing_resource = true, name = "credentials", resource_group_key = "shared" }
  }
  managed_identities = {
    scripts = { creation_enabled = false, is_existing_resource = true, name = "scripts", resource_group_key = "shared" }
  }
  active_directory_configurations = {
    shared = {
      domain_name         = "ad.example.com"
      domain_guid         = "00000000-0000-0000-0000-000000000002"
      domain_sid          = "S-1-5-21-1-2-3"
      forest_name         = "ad.example.com"
      netbios_domain_name = "EXAMPLE"
    }
  }
  virtual_machine_specifications = {
    linux = {
      admin_username     = "azureuser"
      image_reference    = { publisher = "Canonical", offer = "0001-com-ubuntu-server-jammy", sku = "22_04-lts" }
      network_interfaces = {}
      os_disk            = {}
      os_type            = "Linux"
      vm_size            = "Standard_D4s_v5"
    }
    windows = {
      admin_username     = "azureuser"
      image_reference    = { publisher = "MicrosoftWindowsServer", offer = "WindowsServer", sku = "2022-datacenter-azure-edition" }
      network_interfaces = {}
      os_disk            = {}
      os_type            = "Windows"
      vm_size            = "Standard_D4s_v5"
    }
  }
  deployment_scripts = {
    linux_join = {
      active_directory_key = "shared"
      join_user            = "join-account"
      os_type              = "Linux"
      managed_identity_key = "scripts"
      runtime_version      = "12.0"
      script_uri           = "https://example.com/domain-join.ps1"
      script_sha256        = "0000000000000000000000000000000000000000000000000000000000000000"
      credential_secret = {
        key_vault_key  = "credentials"
        secret_name    = "linux-domain-join"
        secret_version = "00000000000000000000000000000001"
      }
    }
  }
  virtual_machine_extensions = {
    windows_join = {
      active_directory_key = "shared"
      join_user            = "EXAMPLE\\join-account"
      os_type              = "Windows"
      protected_settings_secret = {
        key_vault_key  = "credentials"
        secret_name    = "windows-domain-join"
        secret_version = "00000000000000000000000000000001"
      }
      windows = {}
    }
  }
  data_disk_sets = {
    application = {
      disks = {
        first  = { lun = 0, disk_size_gb = 128 }
        second = { lun = 1, disk_size_gb = 128 }
      }
    }
  }
  logical_volumes = {
    linux_data = {
      data_disk_set_key = "application"
      linux             = { volume_group_name = "application", logical_volume_name = "data", mount_path = "/srv/data" }
    }
    windows_data = {
      data_disk_set_key = "application"
      windows           = { pool_name = "application", virtual_disk_name = "data", drive_letter = "F" }
    }
  }
}

run "vm_and_vmss_reuse_independent_disk_and_ad_profiles" {
  command = plan
  variables {
    virtual_machines = {
      first = { resource_group_key = "shared", specification_key = "linux", deployment_script_keys = ["linux_join"], logical_volume_keys = ["linux_data"] }
    }
    virtual_machine_scale_sets = {
      second = { resource_group_key = "shared", specification_key = "windows", extension_keys = ["windows_join"], logical_volume_keys = ["windows_data"] }
    }
    azure_files_authentication = {
      files = { directory_type = "AD", active_directory_key = "shared", storage_sid = "S-1-5-21-1-2-3-1000" }
    }
    storage_accounts = { files = { resource_group_key = "shared", azure_files_authentication_key = "files" } }
  }
  assert {
    condition = (
      var.virtual_machine_specifications["linux"].os_disk.storage_account_type == "Premium_ZRS" &&
      var.virtual_machine_specifications["linux"].os_disk.network_access_policy == "DenyAll" &&
      var.virtual_machine_specifications["linux"].os_disk.public_network_access == "Disabled" &&
      var.data_disk_sets["application"].disks["first"].public_network_access == "Disabled" &&
      !var.logical_volumes["linux_data"].initialize_empty_disks
    )
    error_message = "Disk redundancy/private access and non-destructive guest defaults must hold when profiles are consumed by VMs/VMSS."
  }
}

run "rejects_unmanaged_vmss_even_with_family_disabled" {
  command = plan
  variables {
    enabled_resources          = {}
    virtual_machine_scale_sets = { forbidden = { creation_enabled = false, is_existing_resource = true, name = "external", resource_group_key = "shared" } }
  }
  expect_failures = [var.virtual_machine_scale_sets]
}

run "rejects_deployment_script_on_unmanaged_vm" {
  command = plan
  variables {
    virtual_machines = {
      forbidden = { creation_enabled = false, is_existing_resource = true, name = "external", resource_group_key = "shared", deployment_script_keys = ["linux_join"] }
    }
  }
  expect_failures = [var.virtual_machines]
}

run "rejects_wrong_extension_os" {
  command = plan
  variables {
    virtual_machines = { invalid = { resource_group_key = "shared", specification_key = "linux", extension_keys = ["windows_join"] } }
  }
  expect_failures = [var.virtual_machines]
}

run "rejects_wrong_volume_os_on_vmss" {
  command = plan
  variables {
    virtual_machine_scale_sets = { invalid = { resource_group_key = "shared", specification_key = "linux", logical_volume_keys = ["windows_data"] } }
  }
  expect_failures = [var.virtual_machine_scale_sets]
}

run "rejects_reusing_luns_across_selected_disk_sets" {
  command = plan
  variables {
    data_disk_sets = {
      first  = { disks = { data = { lun = 0, disk_size_gb = 128 } } }
      second = { disks = { data = { lun = 0, disk_size_gb = 128 } } }
    }
    logical_volumes  = {}
    virtual_machines = { invalid = { resource_group_key = "shared", data_disk_set_keys = ["first", "second"] } }
  }
  expect_failures = [var.virtual_machines]
}

run "rejects_duplicate_luns_within_disk_set" {
  command = plan
  variables {
    data_disk_sets = {
      invalid = { disks = { first = { lun = 0, disk_size_gb = 128 }, second = { lun = 0, disk_size_gb = 128 } } }
    }
    logical_volumes = {}
  }
  expect_failures = [var.data_disk_sets]
}

run "rejects_selecting_disk_set_directly_and_through_volume" {
  command = plan
  variables {
    virtual_machine_scale_sets = {
      invalid = { resource_group_key = "shared", specification_key = "linux", data_disk_set_keys = ["application"], logical_volume_keys = ["linux_data"] }
    }
  }
  expect_failures = [var.virtual_machine_scale_sets]
}

run "rejects_striperequest_with_one_disk" {
  command = plan
  variables {
    data_disk_sets = { single = { disks = { data = { lun = 0, disk_size_gb = 128 } } } }
    logical_volumes = {
      invalid = { data_disk_set_key = "single", linux = { volume_group_name = "data", logical_volume_name = "data", mount_path = "/srv/data" } }
    }
  }
  expect_failures = [var.logical_volumes]
}

run "rejects_ambiguous_os_volume_and_root_mount" {
  command = plan
  variables {
    logical_volumes = {
      invalid = {
        data_disk_set_key = "application"
        linux             = { volume_group_name = "data", logical_volume_name = "data", mount_path = "/" }
        windows           = { pool_name = "data", virtual_disk_name = "data", drive_letter = "C" }
      }
    }
  }
  expect_failures = [var.logical_volumes]
}

run "rejects_public_import_export_without_explicit_enable" {
  command = plan
  variables {
    data_disk_sets  = { invalid = { disks = { data = { lun = 0, disk_size_gb = 128, network_access_policy = "AllowAll" } } } }
    logical_volumes = {}
  }
  expect_failures = [var.data_disk_sets]
}

run "accepts_explicit_private_disk_access_reference" {
  command = plan
  variables {
    data_disk_sets = {
      application = {
        disks = {
          first  = { lun = 0, disk_size_gb = 128, network_access_policy = "AllowPrivate", disk_access_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/shared/providers/Microsoft.Compute/diskAccesses/private" }
          second = { lun = 1, disk_size_gb = 128 }
        }
      }
    }
  }
}

run "rejects_reusing_account_sid_across_storage_accounts" {
  command = plan
  variables {
    azure_files_authentication = { files = { directory_type = "AD", active_directory_key = "shared", storage_sid = "S-1-5-21-1-2-3-1000" } }
    storage_accounts = {
      first  = { resource_group_key = "shared", azure_files_authentication_key = "files" }
      second = { resource_group_key = "shared", azure_files_authentication_key = "files" }
    }
  }
  expect_failures = [var.storage_accounts]
}

run "rejects_reusing_account_sid_through_authentication_aliases" {
  command = plan
  variables {
    azure_files_authentication = {
      first  = { directory_type = "AD", active_directory_key = "shared", storage_sid = "S-1-5-21-1-2-3-1000" }
      second = { directory_type = "AD", active_directory_key = "shared", storage_sid = "S-1-5-21-1-2-3-1000" }
    }
    storage_accounts = {
      first  = { resource_group_key = "shared", azure_files_authentication_key = "first" }
      second = { resource_group_key = "shared", azure_files_authentication_key = "second" }
    }
  }
  expect_failures = [var.storage_accounts]
}

run "accounts_share_domain_metadata_but_have_distinct_storage_sids" {
  command = plan
  variables {
    azure_files_authentication = {
      first  = { directory_type = "AD", active_directory_key = "shared", storage_sid = "S-1-5-21-1-2-3-1000" }
      second = { directory_type = "AD", active_directory_key = "shared", storage_sid = "S-1-5-21-1-2-3-1001" }
    }
    storage_accounts = {
      first  = { resource_group_key = "shared", azure_files_authentication_key = "first" }
      second = { resource_group_key = "shared", azure_files_authentication_key = "second" }
    }
  }
}

run "rejects_deployment_script_without_valid_digest" {
  command = plan
  variables {
    deployment_scripts = {
      invalid = {
        active_directory_key = "shared"
        join_user            = "join-account"
        os_type              = "Linux"
        managed_identity_key = "scripts"
        runtime_version      = "12.0"
        script_uri           = "https://example.com/join.ps1"
        script_sha256        = "unverified"
        credential_secret    = { key_vault_key = "credentials", secret_name = "join", secret_version = "00000000000000000000000000000001" }
      }
    }
  }
  expect_failures = [var.deployment_scripts]
}

run "rejects_null_required_extension_fields_without_expression_errors" {
  command = plan
  variables {
    virtual_machine_extensions = {
      invalid = { active_directory_key = null, join_user = null, os_type = "Windows", protected_settings_secret = null }
    }
  }
  expect_failures = [var.virtual_machine_extensions]
}

run "linux_cannot_select_native_windows_domain_join_extension" {
  command = plan
  variables {
    virtual_machine_extensions = {
      invalid = {
        active_directory_key      = "shared"
        join_user                 = "join-account"
        os_type                   = "Linux"
        protected_settings_secret = { key_vault_key = "credentials", secret_name = "join", secret_version = "00000000000000000000000000000001" }
      }
    }
  }
  expect_failures = [var.virtual_machine_extensions]
}

run "rejects_script_target_os_mismatch" {
  command = plan
  variables {
    virtual_machine_scale_sets = { invalid = { resource_group_key = "shared", specification_key = "windows", deployment_script_keys = ["linux_join"] } }
  }
  expect_failures = [var.virtual_machine_scale_sets]
}

run "rejects_competing_native_and_script_domain_join_writers" {
  command = plan
  variables {
    deployment_scripts = {
      windows_join = {
        active_directory_key = "shared"
        join_user            = "join-account"
        os_type              = "Windows"
        managed_identity_key = "scripts"
        runtime_version      = "12.0"
        script_uri           = "https://example.com/domain-join.ps1"
        script_sha256        = "0000000000000000000000000000000000000000000000000000000000000000"
        credential_secret    = { key_vault_key = "credentials", secret_name = "join", secret_version = "00000000000000000000000000000001" }
      }
    }
    virtual_machines = {
      invalid = { resource_group_key = "shared", specification_key = "windows", extension_keys = ["windows_join"], deployment_script_keys = ["windows_join"] }
    }
  }
  expect_failures = [var.virtual_machines]
}

run "accepts_explicit_lrs_and_public_disk_export_override" {
  command = plan
  variables {
    virtual_machine_specifications = {
      linux = {
        admin_username     = "azureuser"
        image_reference    = { publisher = "Canonical", offer = "0001-com-ubuntu-server-jammy", sku = "22_04-lts" }
        network_interfaces = {}
        os_disk            = { storage_account_type = "Premium_LRS", network_access_policy = "AllowAll", public_network_access = "Enabled" }
        os_type            = "Linux"
        vm_size            = "Standard_D4s_v5"
      }
    }
  }
}

run "rejects_unknown_deployment_script_identity" {
  command = plan
  variables {
    deployment_scripts = {
      invalid = {
        os_type              = "Linux"
        managed_identity_key = "missing"
        runtime_version      = "12.0"
        script_uri           = "https://example.com/configure.ps1"
        script_sha256        = "0000000000000000000000000000000000000000000000000000000000000000"
      }
    }
  }
  expect_failures = [var.deployment_scripts]
}

run "active_guest_script_requires_available_identity" {
  command = plan
  variables {
    managed_identities = { scripts = { creation_enabled = false } }
    virtual_machines   = { invalid = { resource_group_key = "shared", specification_key = "linux", deployment_script_keys = ["linux_join"] } }
  }
  expect_failures = [var.virtual_machines]
}

run "disabled_guest_work_retains_known_identity_reference" {
  command = plan
  variables {
    enabled_resources  = {}
    managed_identities = { scripts = { creation_enabled = false } }
    virtual_machines   = { planned = { resource_group_key = "shared", specification_key = "linux", deployment_script_keys = ["linux_join"] } }
  }
}
