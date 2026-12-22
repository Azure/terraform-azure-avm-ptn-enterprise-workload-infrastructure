variable "location" {
  type        = string
  description = "The Azure region in which to create the resource group."
  nullable    = false
}

variable "name" {
  type        = string
  description = "The name of the resource group."
  nullable    = false
}

variable "parent_id" {
  type        = string
  description = "The existing subscription scope into which the resource group is deployed, independently of the provider's default subscription."
  nullable    = false

  validation {
    condition     = can(provider::azapi::parse_resource_id("Microsoft.Resources/subscriptions", var.parent_id))
    error_message = "parent_id must be a subscription resource ID."
  }
}

variable "ignore_body_changes" {
  type = object({
    resources_resource_groups = optional(list(string), [])
  })
  default     = {}
  description = "Body-relative dot paths ignored for resources_resource_groups. Ignored configuration is not sent to Azure until the path is removed; changes take effect after apply."
  nullable    = false
}

variable "resource_types" {
  type = object({
    resources_resource_groups = optional(string, "Microsoft.Resources/resourceGroups@2025-04-01")
  })
  default     = {}
  description = "AzAPI type/version override for the resources_resource_groups resource."
  nullable    = false
}

variable "retry" {
  type = object({
    error_message_regex  = optional(list(string), ["409 Conflict"])
    interval_seconds     = optional(number)
    max_interval_seconds = optional(number)
  })
  default     = null
  description = "Retry options for every owned resource: error_message_regex, interval_seconds, and max_interval_seconds. Null uses provider defaults."
}

variable "tags" {
  type        = map(string)
  default     = null
  description = "Tags applied to the resource group."
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default     = null
  description = "Optional create, read, update, and delete timeouts as Go duration strings, applied to every owned resource."
}
