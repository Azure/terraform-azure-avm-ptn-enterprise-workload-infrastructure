mock_provider "azapi" {}

variables {
  kind      = "ReadOnly"
  name      = "test-lock"
  parent_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test"
}

run "serializes_lock_level_and_uses_actual_scope" {
  command = apply
  module {
    source = "./modules/resource_lock"
  }
  assert {
    condition = (
      azapi_resource.this.body.properties.level == "ReadOnly" &&
      azapi_resource.this.parent_id == var.parent_id &&
      output.resource_id == azapi_resource.this.id
    )
    error_message = "The extension must serialize the ARM lock level and preserve its selected parent scope."
  }
}

run "rejects_missing_descendant_identity_before_locking" {
  command = plan
  module {
    source = "./modules/resource_lock"
  }
  variables {
    child_resource_ids = [""]
  }
  expect_failures = [azapi_resource.this]
}
