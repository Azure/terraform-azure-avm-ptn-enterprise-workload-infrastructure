output "name" {
  value       = azapi_resource.this.name
  description = "The resource-group name."
}

output "resource_id" {
  value       = azapi_resource.this.id
  description = "The deployed resource-group ID, suitable for managed parent dependencies."
}
