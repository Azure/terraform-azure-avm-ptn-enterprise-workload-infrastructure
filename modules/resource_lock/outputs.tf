output "name" {
  value       = azapi_resource.this.name
  description = "The management-lock name."
}

output "resource_id" {
  value       = azapi_resource.this.id
  description = "The management-lock resource ID."
}
