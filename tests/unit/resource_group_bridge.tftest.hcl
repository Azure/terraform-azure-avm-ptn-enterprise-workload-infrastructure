mock_provider "azapi" {}

variables {
  location  = "eastus2"
  name      = "test-group"
  parent_id = "/subscriptions/00000000-0000-0000-0000-00000000000a"
}

run "uses_explicit_subscription_scope_and_exports_provider_id" {
  command = apply
  module {
    source = "./modules/resource_group"
  }
  override_resource {
    target = azapi_resource.this
    values = { id = "/subscriptions/00000000-0000-0000-0000-00000000000a/resourceGroups/provider-group" }
  }
  assert {
    condition = (
      azapi_resource.this.parent_id == var.parent_id &&
      azapi_resource.this.location == "eastus2" &&
      output.resource_id == "/subscriptions/00000000-0000-0000-0000-00000000000a/resourceGroups/provider-group" &&
      output.name == var.name
    )
    error_message = "The bridge must use its explicit subscription parent and export the provider's actual resource ID."
  }
}

run "forwards_api_retry_timeouts_and_tags" {
  command = plan
  module {
    source = "./modules/resource_group"
  }
  variables {
    resource_types = { resources_resource_groups = "Microsoft.Resources/resourceGroups@2022-09-01" }
    retry          = { error_message_regex = ["Transient"], interval_seconds = 2, max_interval_seconds = 5 }
    timeouts       = { create = "20m", read = "2m", update = "20m", delete = "20m" }
    tags           = { environment = "test" }
  }
  assert {
    condition = (
      azapi_resource.this.type == "Microsoft.Resources/resourceGroups@2022-09-01" &&
      azapi_resource.this.retry.interval_seconds == 2 &&
      azapi_resource.this.retry.max_interval_seconds == 5 &&
      azapi_resource.this.timeouts.create == "20m" &&
      azapi_resource.this.tags["environment"] == "test"
    )
    error_message = "The bridge must preserve type, retry, timeout and tag controls."
  }
}

run "rejects_resource_group_instead_of_subscription_parent" {
  command = plan
  module {
    source = "./modules/resource_group"
  }
  variables {
    parent_id = "/subscriptions/00000000-0000-0000-0000-00000000000a/resourceGroups/wrong-scope"
  }
  expect_failures = [var.parent_id]
}
