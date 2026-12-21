variable "private_endpoints" {
  type = map(object({
    resource_type             = string
    subresource_name          = string
    private_link_dns_zone_key = string
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable Private Link presets, not endpoint instances. Each alias maps resource_type and subresource_name to one private_link_dns_zones entry.
resource_type selects storage_accounts or key_vaults. Storage subresources select the blob, dfs, file, queue, table, or web service (and supported secondary services); Key Vault uses vault.
Each service's nested private_endpoints map selects a preset_key, subnet_key, optional ASG keys, and endpoint instance settings. The owning service creates the endpoint through its supported AVM interface.
These presets have no creation/ownership flags, target ARM IDs, subnet, or resource-group identity. enabled_resources.private_endpoints gates nested endpoint creation, not preset definitions.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.private_endpoints : value == null ? false :
      value.resource_type == null || value.subresource_name == null || value.private_link_dns_zone_key == null ? false :
      trimspace(key) != "" &&
      (value.resource_type == "key_vaults" ? value.subresource_name == "vault" :
      value.resource_type == "storage_accounts" && contains(["blob", "blob_secondary", "dfs", "dfs_secondary", "file", "queue", "queue_secondary", "table", "table_secondary", "web", "web_secondary"], value.subresource_name)) &&
      lookup(var.private_link_dns_zones, value.private_link_dns_zone_key, null) != null
    ])
    error_message = "Private-endpoint presets require a supported service/subresource and a defined private_link_dns_zone_key."
  }
}
