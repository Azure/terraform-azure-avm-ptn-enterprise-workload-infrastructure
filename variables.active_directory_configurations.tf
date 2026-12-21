variable "active_directory_configurations" {
  type = map(object({
    domain_name         = string
    computer_ou_path    = optional(string, "")
    domain_guid         = optional(string, "")
    domain_sid          = optional(string, "")
    forest_name         = optional(string, "")
    netbios_domain_name = optional(string, "")
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft shared, nonsecret AD DS domain descriptors used by Azure Files authentication and Windows/Linux domain-join extension profiles.
domain_name is the AD DNS domain. computer_ou_path optionally selects the computer-account OU; extension profiles may override it.
domain_guid, domain_sid, forest_name, and netbios_domain_name describe the domain and are required when the descriptor is consumed by Azure Files AD authentication; VM joining alone does not require these fields.
Storage-account SIDs belong to individual azure_files_authentication profiles, never this shared domain descriptor.
No domain passwords, private keys, or secret values are accepted. Domain controllers, DNS resolution, trust, permissions, and directory/account lifecycle are external prerequisites.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.active_directory_configurations : value == null ? false :
      trimspace(key) != "" && can(regex("^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)+$", value.domain_name)) &&
      (value.domain_guid == "" || can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", value.domain_guid))) &&
      (value.domain_sid == "" || can(regex("^S-1-[0-9]+(-[0-9]+)+$", value.domain_sid))) &&
      (value.netbios_domain_name == "" || can(regex("^[A-Za-z0-9][A-Za-z0-9-]{0,14}$", value.netbios_domain_name)))
    ])
    error_message = "AD descriptors require non-empty keys, a DNS domain, and valid GUID/SID/NetBIOS metadata when supplied."
  }
}
