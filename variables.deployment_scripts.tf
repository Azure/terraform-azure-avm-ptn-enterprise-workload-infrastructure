variable "deployment_scripts" {
  type = map(object({
    managed_identity_key = string
    os_type              = string
    runtime_version      = string
    script_uri           = string
    script_sha256        = string
    active_directory_key = optional(string, "")
    cleanup_preference   = optional(string, "OnSuccess")
    computer_ou_path     = optional(string, "")
    creation_enabled     = optional(bool, true)
    credential_secret = optional(object({
      key_vault_key  = string
      secret_name    = string
      secret_version = string
    }))
    environment_variables = optional(map(string), {})
    force_update_tag      = optional(string, "")
    join_user             = optional(string, "")
    kind                  = optional(string, "AzurePowerShell")
    retention_hours       = optional(number, 24)
    timeout_minutes       = optional(number, 30)
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable Azure Deployment Scripts profiles selected by VM/VMSS deployment_script_keys, not VM Custom Script Extensions.
kind selects AzurePowerShell (default) or AzureCLI; runtime_version pins a service-supported runtime. script_uri is a credential-free HTTPS artifact URI; script_sha256 pins its content.
The eventual adapter must run a trusted container-side bootstrap that verifies the digest before executing the artifact; script_sha256 is not a native primaryScriptUri property.
managed_identity_key selects a user-assigned identity for the deployment-script container. environment_variables contains nonsecret named values only; no passwords, tokens, SAS URLs, or inline secrets belong in these inputs.
os_type identifies the target guest OS (Linux/Windows), not the container runtime. active_directory_key optionally selects shared AD metadata for joining; then join_user and credential_secret (Key Vault key, secret name, version) are required. computer_ou_path optionally overrides the domain OU.
The script retrieves credentials at runtime using its identity; Terraform must not read secret values. Generic non-domain scripts omit AD/join/credential fields.
creation_enabled combines with enabled_resources.deployment_scripts and the owning VM/VMSS creation gates. The owner creates a script instance per selected compute target; these are profiles, not independently referenced Azure deployment-script resources.
cleanup_preference is OnSuccess (default), Always, or OnExpiration. retention_hours is 1-26 (default 24); timeout_minutes is 1-1440 (default 30), serialized to ISO 8601 by the adapter. force_update_tag is an explicit rerun token, never a timestamp generated on every plan.
Azure Deployment Scripts execute in containers, not directly on the VM. Guest work requires an explicitly authorized orchestration operation, such as Run Command, least-privilege RBAC, network/secret access, and idempotent caller-owned code. Never mutate unmanaged target VMs.
A VMSS-targeted deployment script handles explicitly enumerated current instances only; it is not an automatic scale-out/domain-join mechanism. Future-instance enrollment and convergence need a separately verified lifecycle design before provisioning is implemented.
These draft descriptors do not execute scripts, issue guest commands, or prove artifact/runtime/identity readiness. Custom Script Extension is not selected by this contract.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.deployment_scripts : value == null ? false :
      trimspace(key) != "" && contains(["Linux", "Windows"], value.os_type == null ? "" : value.os_type) &&
      contains(["AzurePowerShell", "AzureCLI"], value.kind) &&
      can(regex("^[0-9]+\\.[0-9]+(\\.[0-9]+)?$", value.runtime_version)) &&
      can(regex("^https://[^/@?#[:space:]]+/[^?#[:space:]]+$", value.script_uri)) &&
      can(regex("^[A-Fa-f0-9]{64}$", value.script_sha256)) &&
      lookup(var.managed_identities, value.managed_identity_key == null ? "" : value.managed_identity_key, null) != null &&
      contains(["Always", "OnSuccess", "OnExpiration"], value.cleanup_preference) &&
      value.retention_hours >= 1 && value.retention_hours <= 26 && floor(value.retention_hours) == value.retention_hours &&
      value.timeout_minutes >= 1 && value.timeout_minutes <= 1440 && floor(value.timeout_minutes) == value.timeout_minutes &&
      alltrue([for name, entry in value.environment_variables : can(regex("^[A-Za-z_][A-Za-z0-9_]*$", name)) && entry != null]) &&
      (value.active_directory_key == "" ?
        value.join_user == "" && value.credential_secret == null && value.computer_ou_path == "" :
        lookup(var.active_directory_configurations, value.active_directory_key, null) != null && trimspace(value.join_user) != "" &&
        (value.credential_secret == null ? false :
          lookup(var.key_vaults, value.credential_secret.key_vault_key == null ? "" : value.credential_secret.key_vault_key, null) != null &&
          can(regex("^[A-Za-z0-9-]{1,127}$", value.credential_secret.secret_name)) &&
      can(regex("^[A-Fa-f0-9]{32}$", value.credential_secret.secret_version))))
    ])
    error_message = "Deployment scripts require a supported target/runtime, pinned HTTPS artifact, known identity, bounded lifecycle controls, and complete optional AD/secret references."
  }
}
