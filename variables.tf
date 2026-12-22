variable "enable_telemetry" {
  type        = bool
  default     = true
  description = <<DESCRIPTION
This variable controls whether or not telemetry is enabled for the module.
For more information see <https://aka.ms/avm/telemetryinfo>.
If it is set to false, then no telemetry will be collected.
DESCRIPTION
  nullable    = false
}

variable "enabled_resources" {
  type = map(bool)
  default = {
    application_gateways                = true
    application_security_groups         = true
    capacity_reservation_groups         = true
    ddos_protection_plans               = true
    deployment_scripts                  = true
    key_vaults                          = true
    load_balancers                      = true
    maintenance_configurations          = true
    managed_identities                  = true
    nat_gateways                        = true
    network_security_groups             = true
    network_security_perimeters         = true
    network_security_perimeter_profiles = true
    private_dns_zones                   = true
    private_endpoints                   = true
    private_link_dns_zones              = true
    public_ip_addresses                 = true
    resource_groups                     = true
    route_tables                        = true
    storage_accounts                    = true
    storage_containers                  = true
    storage_file_shares                 = true
    storage_queues                      = true
    storage_tables                      = true
    subnets                             = true
    virtual_machine_scale_sets          = true
    virtual_machines                    = true
    virtual_networks                    = true
    virtual_network_peerings            = true
    web_application_firewall_policies   = true
  }
  description = <<DESCRIPTION
Draft creation switches, keyed by resource family. The default map enables every supported family.
Supplying a map replaces the default: omitted families in that map are disabled, and {} disables all creation.
Enabling a family does not create resources without corresponding catalog entries.
Each entry also has creation_enabled (default true); both switches must permit creation.
Azure resource catalogs use is_existing_resource=true with creation_enabled=false for unmanaged references, independent of the family gate. VMSS is managed-only; peerings and service children have no unmanaged-reference mode.
The private_endpoints catalog contains reusable configuration presets; its family gate controls nested endpoints on services. Storage child-family gates combine with the owning storage_accounts gate.
Existing references require an explicit name and a valid parent key; is_existing_resource=true with creation_enabled=true is invalid.
Disabling a managed resource can destroy it; this is not a pause-management feature.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue([
      for key, enabled in var.enabled_resources : enabled != null && contains([
        "application_gateways", "application_security_groups", "capacity_reservation_groups", "ddos_protection_plans", "deployment_scripts",
        "key_vaults", "load_balancers", "maintenance_configurations", "managed_identities",
        "nat_gateways", "network_security_groups", "network_security_perimeters", "network_security_perimeter_profiles",
        "private_dns_zones", "private_endpoints", "private_link_dns_zones", "public_ip_addresses", "resource_groups",
        "route_tables", "storage_accounts", "storage_containers", "storage_file_shares", "storage_queues", "storage_tables", "subnets", "virtual_machine_scale_sets",
        "virtual_machines", "virtual_networks", "virtual_network_peerings", "web_application_firewall_policies"
      ], key)
    ])
    error_message = "enabled_resources must contain only documented resource-family keys with non-null boolean values."
  }
}

variable "location" {
  type        = string
  default     = null
  description = "The Azure region for telemetry and the fallback location for managed foundation resources. With telemetry disabled, it may be omitted only when every managed resource group and VNet has its own non-empty location, or none is created."

  validation {
    condition     = !var.enable_telemetry || var.location != null
    error_message = "The location must not be null when telemetry is enabled."
  }

  validation {
    condition = alltrue(concat(
      [for value in var.resource_groups : value == null ? true : value.is_existing_resource || !value.creation_enabled || !lookup(var.enabled_resources, "resource_groups", false) ? true : value.location != "" ? trimspace(value.location) != "" : var.location == null ? false : trimspace(var.location) != ""],
      [for value in var.virtual_networks : value == null ? true : value.is_existing_resource || !value.creation_enabled || !lookup(var.enabled_resources, "virtual_networks", false) ? true : value.location != "" ? trimspace(value.location) != "" : var.location == null ? false : trimspace(var.location) != ""]
    ))
    error_message = "Every managed resource group and VNet requires a non-empty entry location or root location."
  }
}

variable "naming_context" {
  type        = map(string)
  default     = {}
  description = <<DESCRIPTION
Draft literal token values for naming_conventions, for example workload, environment, region, and suffix.
The reserved resource_key token is the resource's map key and cannot be overridden here.
Templates are literal substitutions, not Terraform expressions. Resolution currently renders resource-group, VNet, and subnet names only.
DESCRIPTION
  nullable    = false

  validation {
    condition     = !contains(keys(var.naming_context), "resource_key") && alltrue([for token, value in var.naming_context : can(regex("^[a-z][a-z0-9_]*$", token)) && value != null])
    error_message = "Naming tokens must be snake_case, have non-null values, and must not redefine resource_key."
  }
}

variable "naming_conventions" {
  type = object({
    application_gateways              = optional(string, "agw-{resource_key}")
    application_security_groups       = optional(string, "asg-{resource_key}")
    capacity_reservation_groups       = optional(string, "crg-{resource_key}")
    ddos_protection_plans             = optional(string, "ddos-{resource_key}")
    key_vaults                        = optional(string, "kv-{resource_key}")
    load_balancers                    = optional(string, "lb-{resource_key}")
    maintenance_configurations        = optional(string, "mc-{resource_key}")
    managed_identities                = optional(string, "id-{resource_key}")
    nat_gateways                      = optional(string, "nat-{resource_key}")
    network_security_groups           = optional(string, "nsg-{resource_key}")
    network_security_perimeters       = optional(string, "nsp-{resource_key}")
    private_dns_zones                 = optional(string, "{resource_key}")
    private_endpoints                 = optional(string, "pe-{resource_key}")
    private_link_dns_zones            = optional(string, "{resource_key}")
    public_ip_addresses               = optional(string, "pip-{resource_key}")
    resource_groups                   = optional(string, "rg-{resource_key}")
    route_tables                      = optional(string, "rt-{resource_key}")
    storage_accounts                  = optional(string, "st{resource_key}")
    subnets                           = optional(string, "snet-{resource_key}")
    virtual_machine_scale_sets        = optional(string, "vmss-{resource_key}")
    virtual_machines                  = optional(string, "vm-{resource_key}")
    virtual_networks                  = optional(string, "vnet-{resource_key}")
    web_application_firewall_policies = optional(string, "waf-{resource_key}")
  })
  default     = {}
  description = <<DESCRIPTION
Draft family-specific naming templates. Each attribute selects that family's template; omitted attributes use the defaults shown in the type.
Precedence is an explicit resource name, then the supplied family template, then the family default.
Tokens use {token}; resource_key comes from the resource map, and other tokens come from naming_context.
Existing resources are never renamed. Defaults are starting points, not guarantees of Azure validity or global uniqueness.
Resource-group, VNet, and subnet resolution renders names and rejects unresolved tokens for active entries. Other families, collision detection, and complete family-specific Azure name validation remain deferred.
DESCRIPTION
  nullable    = false

  validation {
    condition = alltrue(flatten([
      for family, catalog in {
        resource_groups  = var.resource_groups
        virtual_networks = var.virtual_networks
        subnets          = var.subnets
        } : [
        for key, value in catalog : value == null ? true :
        value.is_existing_resource || !value.creation_enabled || !lookup(var.enabled_resources, family, false) ? true :
        can(regex("^[^{}]+$", trimspace(value.name != "" ? value.name : join("", [
          for part in regexall("\\{[^{}]*\\}|[^{}]+|[{}]", var.naming_conventions[family]) :
          part == "{resource_key}" ? key :
          startswith(part, "{") && endswith(part, "}") ? lookup(var.naming_context, substr(part, 1, length(part) - 2), part) : part
        ]))))
      ]
    ]))
    error_message = "Managed resource-group, VNet, and subnet names must be non-empty and contain no unresolved naming tokens or braces."
  }
}

variable "tags" {
  type        = map(string)
  default     = null
  description = "Module-wide fallback tags applied to managed resource groups and VNets. A resource's supplied map replaces these tags, including an empty map. Existing references are never tagged."
}
