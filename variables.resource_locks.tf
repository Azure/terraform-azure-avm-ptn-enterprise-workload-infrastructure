variable "resource_locks" {
  type = map(object({
    enabled = optional(bool, true)
    kind    = optional(string, "CanNotDelete")
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable management-lock descriptors selected by resource lock_key.
enabled defaults true; false explicitly disables the selected descriptor. kind is CanNotDelete (default) or ReadOnly.
An empty lock_key means no lock. Enabled locks may target only resources managed by this module, including managed resources in existing resource groups.
The eventual resource-owning AVM adapter must translate the descriptor to its canonical lock interface; this map creates no standalone locks.
ReadOnly can prevent normal operations; inherited locks and eventual consistency affect updates and teardown. Locks protect ARM operations, not storage data-plane contents.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.resource_locks : value == null ? false :
      trimspace(key) != "" && contains(["CanNotDelete", "ReadOnly"], value.kind)
    ])
    error_message = "Lock descriptors require non-empty keys and kind CanNotDelete or ReadOnly."
  }
}
