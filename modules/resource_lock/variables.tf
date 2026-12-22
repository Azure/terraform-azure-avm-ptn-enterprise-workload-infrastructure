variable "kind" {
  type        = string
  description = "Management-lock level: CanNotDelete or ReadOnly."
  nullable    = false

  validation {
    condition     = contains(["CanNotDelete", "ReadOnly"], var.kind)
    error_message = "kind must be CanNotDelete or ReadOnly."
  }
}

variable "name" {
  type        = string
  description = "The name of the management lock."
  nullable    = false
}

variable "parent_id" {
  type        = string
  description = "The ARM scope to lock. This extension resource accepts multiple parent resource types, so type-specific parse_resource_id validation does not apply."
  nullable    = false

  validation {
    condition     = length(var.parent_id) > 0 && (startswith(var.parent_id, "/subscriptions/") || startswith(var.parent_id, "/providers/"))
    error_message = "parent_id must be a fully-qualified ARM resource ID starting with /subscriptions/ or /providers/."
  }
}

variable "child_resource_ids" {
  type        = list(string)
  default     = []
  description = "IDs of selected descendants that must exist before locking their ancestor. Does not delay creation of the ancestor itself."
  nullable    = false
}

variable "ignore_body_changes" {
  type = object({
    authorization_locks = optional(list(string), [])
  })
  default     = {}
  description = "Body-relative dot paths ignored for authorization_locks. Ignored configuration is not sent to Azure; changes take effect after apply."
  nullable    = false
}

variable "resource_types" {
  type = object({
    authorization_locks = optional(string, "Microsoft.Authorization/locks@2020-05-01")
  })
  default     = {}
  description = "AzAPI resource type and API version for authorization_locks."
  nullable    = false
}

variable "retry" {
  type = object({
    error_message_regex  = optional(list(string), ["ScopeLocked"])
    interval_seconds     = optional(number)
    max_interval_seconds = optional(number)
  })
  default     = null
  description = "Retry options: error_message_regex, interval_seconds, and max_interval_seconds. Null uses provider defaults."
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default     = null
  description = "Optional create, read, update, and delete timeouts as Go duration strings."
}
