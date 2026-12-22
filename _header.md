# Enterprise Workload Infrastructure

Enterprise Workload Infrastructure is an Azure Verified Pattern Module that composes infrastructure for complex, multi-tier enterprise workloads.

## Implementation status

The foundation slice provisions **resource groups, virtual networks, and owned
subnets**, with optional descriptor-selected locks. Other workload catalogs remain
interface drafts: supplying those inputs does not create their resources, assign
backend members, or manage DNS. All draft interfaces and resolution outputs remain
subject to change. There is no deployable workload example yet.

Virtual networks and their subnets use the pinned
`Azure/avm-res-network-virtualnetwork/azurerm` module at `0.23.0`. Its legacy
Registry suffix does not imply AzureRM use: this implementation uses AzAPI.
Its interface utility also introduces a transitive `random` provider dependency.
Resource groups temporarily use the local `modules/resource_group` AzAPI helper
because the published resource-group AVM at `0.5.0` derives its subscription from
the provider instead of accepting an explicit `parent_id`. The helper preserves
subscription-alias selection. Replacing it with the patched AVM will require
reviewed state migration; changing the module source alone is not an upgrade path.

Terraform 1.11 or later is required. Each managed resource group and VNet needs
an entry-specific `location` or the root fallback. AVM telemetry is separate:
supply its root `location` or set `enable_telemetry = false` to opt out.
Real-Azure deployment, idempotency, and lock lifecycle behavior have not been
verified; mocked tests do not establish that evidence.

### Foundation resolution outputs

The first resolution slice covers `subscriptions` -> `resource_groups` ->
`virtual_networks` -> `subnets`. Four temporary `resolved_*` outputs expose
scope resolution and managed module results:

| Output | Resolved information |
| --- | --- |
| `resolved_subscriptions` | Alias to normalized subscription GUID and calculated subscription scope. No subscriptions are created or queried. |
| `resolved_resource_groups` | Ownership/creation eligibility, rendered name, location and tags, subscription selection, actual managed ID or constructed existing-reference ID, and calculated preview IDs. |
| `resolved_virtual_networks` | The same metadata plus its selected RG, inherited subscription ancestry, and parent ID taken from the managed RG output when applicable. |
| `resolved_subnets` | Ownership/creation eligibility, selected VNet, inherited ancestry, actual managed subnet ID, resolved parent ID, and calculated preview IDs. |

Maps retain the original input keys. Resource records expose `mode` (`managed`,
`existing`, or `disabled`), `create` (effective creation eligibility), and
`available` (eligible as a dependency in this draft, **not an Azure existence
check**). Disabled entries have neither `resource_id` nor `planned_resource_id`;
they may omit identity fields. Active children cannot resolve through disabled
parents. Existing entries have no owner module instances and trigger no writes;
creating subnets under unmanaged VNets is prohibited.

Existing subnets referenced by rules selected on active managed NSGs are read
through AzAPI. Reads are deduplicated by subnet catalog key and use input-derived
subscription/RG/VNet/subnet identity, not managed resource outputs or broad
`depends_on` edges. Their scopes and subnets must already exist and the caller
needs read permission. Azure's `addressPrefix` and `addressPrefixes` are combined
into sorted, unique `address_prefixes`; empty or invalid results fail rather than
matching all addresses. Managed subnets use configured CIDRs without a read,
avoiding a dependency cycle with their NSG association. Unreferenced existing
subnets, unused rules, and disabled NSGs trigger no reads. Lookup identities,
selection keys, and managed CIDRs must be plan-known for plan-time resolution.
NSG creation and rule attachment remain unwired.

Names use explicit overrides first, otherwise literal family-template/context
substitution. Active entries reject unresolved tokens, unmatched braces, empty
names, and unconstructible identities. Existing references keep their explicit
names and return null location/tags rather than proposing writes. Managed RGs
and VNets inherit location/tags from the root, not from their parent resource;
entry tags replace the root map, including `{}`. Missing root location/tags
remain null and are not invented. Complete Azure name validation and collision
detection are still deferred.

Local definitions live in `locals.<resource_type>.tf`, matching the corresponding
`variables.<resource_type>.tf`; `locals.tf` is reserved for shared values.
Locals separate per-family `normalized_*` inputs from `resolved_*` scope
relationships. Internal `*_to_create` maps select managed entries from the
input-only normalized maps: their keys do not depend on planned IDs or a global
all-resource aggregate. Input keys and ownership/creation gates must be
plan-known. Parent resolution carries selected scope metadata,
not whole nested parent objects. Parallel subscription/RG/VNet branches are not
connected by artificial `depends_on` edges.

All `planned_*_id` fields are calculated strings. They neither create Terraform
resource dependencies nor prove Azure existence. Managed `resource_id` and
`parent_id` fields use owner module outputs, creating implicit dependencies
without serializing unrelated branches. Existing IDs are constructed from their
resolved parent scope. These temporary outputs are not a stable production
resource-output contract.

VNet composition forwards static/IPAM addressing, custom DNS, and direct or
existing-catalog DDoS plan references. Subnet composition forwards prefixes,
delegation service names, service endpoints, private-endpoint policy mode, and
existing-catalog NSG, route-table, and NAT gateway associations. Managed DDoS,
NSG, route-table, and NAT owners are not wired; selecting them for an implemented
attachment fails explicitly. Explicit delegation actions also fail because the
pinned VNet module cannot consume them. Peerings and other resource families
remain unwired.

Resource-group and subnet locks use a separate internal AzAPI helper. Group
locks consume their selected VNet/subnet IDs and subnet-lock outputs so primary
RG creation does not wait on its descendants. VNet locks use the owning AVM's
interface. Explicit subnet locks below a ReadOnly VNet lock are rejected because
the upstream owner cannot order those external child-lock writes. Locks may
block later changes or deletion: disable/remove applicable locks in a separate
apply before changing protected resources. Unlock/relock workflows and Azure
eventual consistency still require real-Azure verification.

### Resource relationship diagrams

These diagrams visualize the **full intended composition of the inputs**, not
the currently implemented foundation alone or a runnable Terraform dependency
graph. Relationships are optional unless the selected scenario requires them.
Nodes represent families of instances, not one shared resource.

**Legend:** solid arrows connect a scope/owner to its resources; dashed arrows
show configuration, key references, or associations, pointing from the consumer
to its dependency. Rounded nodes are reusable configuration; double-bordered
nodes are existing external dependencies. Logical grouping boxes are not Azure
deployment boundaries. Arrows do not represent packet flow.

#### Scope and networking

Subscription aliases select existing subscriptions; they do not create them.
Other resource-group-scoped families in the later diagrams also select
`resource_group_key`; those repeated scope edges are omitted for readability.

```mermaid
flowchart TB
  subscriptions("subscriptions<br/>Existing subscription GUID aliases")
  groups["resource_groups"]
  vnets["virtual_networks"]
  subnets["subnets"]
  nsgs["network_security_groups"]
  rules("network_security_rules")
  tables["route_tables"]
  routes("routes")
  nat["nat_gateways"]
  pips["public_ip_addresses"]
  ddos["ddos_protection_plans"]
  peerings["virtual_network_peerings"]
  ipam[["Existing Network Manager IPAM pools"]]

  subscriptions -->|"subscription_key selects scope"| groups
  groups -->|"resource_group_key selects scope"| vnets
  groups --> nsgs
  groups --> tables
  groups --> nat
  groups --> pips
  groups --> ddos
  vnets -->|"virtual_network_key selects parent"| subnets
  subnets -.->|"network_security_group_key"| nsgs
  subnets -.->|"route_table_key"| tables
  subnets -.->|"nat_gateway_key"| nat
  nsgs -.->|"security_rules"| rules
  tables -.->|"routes"| routes
  nat -.->|"public_ip_address_keys"| pips
  vnets -.->|"ddos_protection_plan_key"| ddos
  pips -.->|"ddos_protection_plan_key"| ddos
  vnets -.->|"ipam_pool_prefix_allocations"| ipam
  peerings -.->|"local / remote VNet keys"| vnets
  peerings -.->|"optional local / remote subnet keys"| subnets
```

New subnets require a managed VNet. Peerings are the explicit exception that
may be created under unmanaged VNets; subnet peering still uses VNet peering
resources, not subnet creation.

#### Compute and ingress

The VM/VMSS owner owns NICs and their IP configurations. Backend-pool membership
is configured on those IP configurations, not by a second NIC writer on a load
balancer or gateway. Address-based backend pools are an alternative to the NIC
relationships shown here.

```mermaid
flowchart TB
  subgraph compute["Compute targets"]
    vms["virtual_machines"]
    vmss["virtual_machine_scale_sets<br/>Managed only"]
  end
  specs("virtual_machine_specifications")
  nics["Per-target NICs / IP configurations"]
  os_disks["Per-target OS disks"]
  subnets["subnets"]
  asgs["application_security_groups"]
  identities["managed_identities"]
  lb["load_balancers"]
  lb_pools["LB backend_pools"]
  appgw["application_gateways"]
  gateway_pools["Gateway backend_pools"]
  sites["Gateway hosted_sites / listeners"]
  pips["public_ip_addresses"]
  probes("health_probes")
  waf["web_application_firewall_policies"]

  vms -.->|"optional Flexible VMSS enrollment"| vmss
  compute -.->|"specification_key"| specs
  compute --> nics
  compute --> os_disks
  compute -.->|"managed_identity_keys"| identities
  nics -.->|"subnet_key"| subnets
  nics -.->|"application_security_group_keys"| asgs
  lb --> lb_pools
  appgw --> gateway_pools
  appgw --> sites
  nics -.->|"load_balancer_key + backend_pool_key"| lb_pools
  nics -.->|"application_gateway_key + backend_pool_key"| gateway_pools
  lb -.->|"frontend subnet_key"| subnets
  lb -.->|"frontend public_ip_address_key"| pips
  appgw -.->|"subnet_key"| subnets
  appgw -.->|"public_ip_address_key"| pips
  appgw -.->|"managed_identity_key"| identities
  lb -.->|"rules.health_probe_key"| probes
  sites -.->|"health_probe_key"| probes
  sites -.->|"backend_pool_key"| gateway_pools
  appgw -.->|"gateway / site waf_policy_key"| waf
```

Gateway sites select private, public, or both listener exposures. Public IP
entries are exclusive across NAT gateways, LB frontends, and gateways; sharing
the catalog node above does not permit sharing one IP between those consumers.

#### Storage, private endpoints, and DNS

Storage child definitions fan out through `storage_account_keys`. Root
`private_endpoints` entries are presets; the actual endpoint instances belong to
each managed service's nested endpoint map.

```mermaid
flowchart TB
  storage["storage_accounts"]
  children["Containers / tables / queues / file shares"]
  definitions("storage_containers / storage_tables<br/>storage_queues / storage_file_shares")
  vaults["key_vaults"]
  endpoints["Service-owned private endpoint instances"]
  presets("private_endpoints<br/>Service/subresource-to-zone presets")
  subnets["subnets"]
  asgs["application_security_groups"]
  zone_groups["Endpoint DNS zone groups<br/>Only when managed here"]
  link_zones["private_link_dns_zones"]
  ordinary_zones["private_dns_zones"]
  links["Each zone's virtual_network_links"]
  vnets["virtual_networks"]

  definitions -.->|"storage_account_keys"| storage
  storage --> children
  definitions -.->|"configure child instances"| children
  storage --> endpoints
  vaults --> endpoints
  endpoints -.->|"preset_key"| presets
  endpoints -.->|"subnet_key"| subnets
  endpoints -.->|"application_security_group_keys"| asgs
  presets -.->|"private_link_dns_zone_key"| link_zones
  endpoints --> zone_groups
  zone_groups -.->|"zone selected by preset"| link_zones
  link_zones --> links
  ordinary_zones --> links
  links -.->|"virtual_network_key"| vnets
```

`private_dns_zone_group_manage = false` delegates zone-group management to
another owner without surrendering the endpoint. Private Link zone links
default to `NxDomainRedirect`; ordinary private-zone links use `Default`.

#### Reusable compute, disk, and AD profiles

Disk sets expand independently for each VM/VMSS instance. Logical-volume and
guest-operation descriptors describe intended configuration, not guest
execution or automatic initialization. Shared AD metadata does not provision
an AD domain; Files authentication retains its account-specific storage SID.

```mermaid
flowchart TB
  compute["VM / VMSS targets"]
  disks("data_disk_sets")
  instances["Per-instance data disks"]
  volumes("logical_volumes")
  extensions("virtual_machine_extensions<br/>Native Windows AD join")
  scripts("deployment_scripts<br/>Container-side orchestration profiles")
  ad("active_directory_configurations")
  files("azure_files_authentication")
  storage["storage_accounts"]
  vaults["key_vaults<br/>Versioned secret references only"]
  identities["managed_identities"]
  maintenance["maintenance_configurations"]
  windows("maintenance_windows")
  capacity["capacity_reservation_groups"]
  reservations["Nested reservations"]

  compute -.->|"data_disk_set_keys"| disks
  compute --> instances
  instances -.->|"disk templates"| disks
  compute -.->|"logical_volume_keys"| volumes
  volumes -.->|"data_disk_set_key"| disks
  compute -.->|"extension_keys"| extensions
  compute -.->|"deployment_script_keys"| scripts
  extensions -.->|"active_directory_key"| ad
  scripts -.->|"optional active_directory_key"| ad
  storage -.->|"azure_files_authentication_key"| files
  files -.->|"active_directory_key when applicable"| ad
  extensions -.->|"protected_settings_secret.key_vault_key"| vaults
  scripts -.->|"credential_secret.key_vault_key for AD join"| vaults
  scripts -.->|"managed_identity_key"| identities
  compute -.->|"maintenance_configuration_keys"| maintenance
  maintenance -.->|"window_key"| windows
  compute -.->|"capacity_reservation_group_key"| capacity
  capacity --> reservations
```

Deployment Scripts execute in containers, not inside guests. Guest commands
require explicit, authorized orchestration; VMSS scripts do not automatically
enroll future scale-out instances.

#### Perimeter, RBAC, and lock ownership

Services opt in to an NSP profile, but the **perimeter owns the association**.
Role assignments and locks likewise belong to their managed resource scopes,
not to the reusable descriptors or the identity receiving access.

```mermaid
flowchart TB
  perimeter["network_security_perimeters"]
  profiles["network_security_perimeter_profiles"]
  rules("network_security_perimeter_access_rules")
  associations["Perimeter-owned service associations"]
  services["Managed storage_accounts / key_vaults"]
  scopes["Managed RBAC scopes<br/>Storage / Key Vault / VM / identity"]
  assignments["Scope-owned role_assignments"]
  identities["managed_identities<br/>Assignment principals"]
  groups[["Existing Entra security groups"]]
  resources["Managed resources supporting locks"]
  locks("resource_locks<br/>enabled + kind descriptors")
  instances["Resource-scoped lock instances"]

  perimeter --> profiles
  perimeter --> associations
  profiles -.->|"access_rule_keys"| rules
  services -.->|"network_security_perimeter opt-in"| associations
  associations -.->|"profile_key"| profiles
  scopes --> assignments
  assignments -.->|"entities.managed_identity_key"| identities
  assignments -.->|"entities.security_group_object_id"| groups
  resources -.->|"lock_key"| locks
  resources --> instances
```

An existing resource group may scope newly managed resources, but existing
resource references do not authorize changes to their owned children,
extensions, locks, or role assignments. The peering exception is described
above; these ownership boundaries apply across all diagrams.

### Shared resource contract

Resource catalogs are maps with stable, plan-known aliases. `subscriptions` maps
aliases to subscription GUIDs; resource groups select `subscription_key`.
Resource-group-scoped catalogs select `resource_group_key`; subnets select their
actual `virtual_network_key` parent. Do not use generated Azure names as relational
identity.

The proposed common fields are:

| Field | Intended meaning |
| --- | --- |
| `is_existing_resource` | Default `false`; `true` identifies an unmanaged reference and requires `creation_enabled = false`, an explicit name, and a valid parent key. |
| `creation_enabled` | Per-entry creation switch, default `true`. |
| `name` | Required explicitly for existing references; otherwise overrides the family naming template for creation. |
| `resource_group_key` | Parent alias in `resource_groups` for resource-group-scoped resources. |
| `location` | Override the root `location` where the resource supports a location. |
| `tags` | Omitted/null inherits root tags; a supplied map replaces them, including `{}` for no tags. |
| `lock_key` | Selects a reusable `resource_locks` descriptor; empty means no explicit lock. Enabled locks require a managed resource. |

`enabled_resources` is the central creation map. Its supported keys are the
resource-family variable names, excluding reusable configuration catalogs.
`private_endpoints` is an exception: its gate controls nested service endpoints,
not the preset definitions. The default map explicitly enables every supported family.
A supplied map replaces that default: omitted families in the supplied map are
disabled, and `{}` disables all creation. An enabled family still needs catalog
entries; empty catalogs create nothing. Both switches must allow creation unless
an existing reference is supplied. Existing and disabled entries may omit
creation-only fields.
Switching off a previously managed resource can plan its destruction; it is not
a way to pause management. A disabled non-existing entry is unavailable
and must not satisfy an active dependency in the future implementation.

Resource catalogs use their parent key and `name` for identity in creation and
reference modes. **VMSS is managed-only**: `is_existing_resource` must remain
`false`, even when creation is disabled. The attribute remains in that schema
only to reject legacy BYOR configurations explicitly, not silently coerce them
into a new deployment. Other resource catalogs use:

| `is_existing_resource` | `creation_enabled` | Intended behavior |
| --- | --- | --- |
| `false` | `true` | Create and manage when the resource's family gate permits it. |
| `false` | `false` | Disabled and unavailable to dependants. |
| `true` | `false` | Reference an existing unmanaged resource, regardless of the family gate. |
| `true` | `true` | Invalid combination. |

Existing references require an explicit non-empty `name` and a parent key
present in the corresponding catalog, even when the family gate is disabled:
resource groups use `subscription_key` from `subscriptions`, resource-group-scoped
resources use `resource_group_key` from `resource_groups`, and subnets use
`virtual_network_key` from `virtual_networks`. Subscription scope is inherited
through this parent chain; it is not repeated on every resource.
For created resources, `name` may fall back to the naming template. Existing
references do not import resources or grant property, child-resource, NIC, or
association ownership. Creation-only settings are not applied to existing references.
New top-level resources may be created in an existing resource group: the group
is a deployment scope, not ownership of those new resources. In contrast,
managed subnet creation requires a managed available VNet. Unmanaged NSGs,
route tables, capacity groups, DNS zones, and NSP parents cannot receive new
rules, routes, reservations, links, profiles, or associations. Unmanaged VMs
cannot receive NIC/storage specifications, disks, guest operations, identities,
maintenance assignments, or VMSS enrollment.
**Peerings are the only unmanaged-resource-parent child-write exception.**
Existing load-balancer frontend declarations may describe read-only public-IP
associations for reservation/conflict detection; they are not write requests.
Changing an already-managed resource to existing or disabled can plan its destruction;
relinquishing management requires a separate state-preserving transition.

Subscription, naming, VM-specification, reusable-rule, route, probe, maintenance-window,
authentication-profile, lock, AD, disk-set, logical-volume, extension,
deployment-script, port, address-space, and private-endpoint-preset catalogs
are configuration catalogs, not independently created resources; they do not
use these ownership flags. Storage-child definitions fan out to their owning
accounts and use `creation_enabled`, not independent account ownership.

### Resource files and integration

| Area | Catalogs |
| --- | --- |
| Scope and naming | `subscriptions`, `resource_groups`, `naming_context`, `naming_conventions`, `enabled_resources` |
| Network | `virtual_networks`, `virtual_network_peerings`, `subnets`, `ddos_protection_plans`, `network_security_groups`, `network_security_rules`, `network_ports`, `network_address_spaces`, `application_security_groups`, `route_tables`, `routes`, `public_ip_addresses`, `nat_gateways` |
| Compute | `virtual_machine_specifications`, `virtual_machines`, `virtual_machine_scale_sets`, `capacity_reservation_groups`, `maintenance_configurations`, `maintenance_windows`, `data_disk_sets`, `logical_volumes`, `virtual_machine_extensions`, `deployment_scripts` |
| Ingress | `load_balancers`, `application_gateways`, `health_probes`, `web_application_firewall_policies` |
| Services | `storage_accounts`, `storage_containers`, `storage_tables`, `storage_queues`, `storage_file_shares`, `azure_files_authentication`, `key_vaults`, `managed_identities`, `network_security_perimeters` |
| Private connectivity | `private_endpoints` presets, `private_link_dns_zones`, ordinary `private_dns_zones` |
| Shared security profiles | `resource_locks`, `active_directory_configurations`, `network_security_perimeter_profiles`, `network_security_perimeter_access_rules` |

Naming precedence is explicit `name`, then a supplied family template, then the
family default. Templates use literal `{token}` substitution with `naming_context`
and the reserved `{resource_key}`. No arbitrary expression evaluation or silent
truncation is intended. Names must eventually satisfy each Azure resource's rules;
the draft defaults do not guarantee global uniqueness.

Load balancer and Application Gateway pools have explicit membership modes. NIC
pools stay defined even without inline addresses. VM/VMSS specifications attach
pool references to the owning NIC's **IP configuration**; there must be no second
writer patching the same NIC or duplicating that membership on the pool.
Address-based pools remain a separate supported design.

NSGs retain AzRI's reusable `allow.in` / `allow.out` / `deny.in` / `deny.out`
rules. Describe server-to-server traffic with `from` and `to`; use
`vm_set.name` to select the ASG representing a server group, whose members are
assigned on their NIC IP configurations. Each NSG selects an unordered set of rule
keys; each rule supplies an explicit priority, unique per NSG and direction:

```hcl
network_ports = { https = "443" }
application_security_groups = {
  web = {}
  api = {}
}
network_security_rules = {
  web_to_api = {
    priority   = 100
    protocol   = "Tcp"
    port_names = ["https"]
    allow = {
      in = {
        from = { vm_set = { name = "web" } }
        to   = { vm_set = { name = "api" } }
      }
    }
  }
}
network_security_groups = {
  api = { security_rules = ["web_to_api"] }
}
```

This example shows the input shape only; it does not deploy or attach rules.

VNets and public IPs select created or unmanaged `ddos_protection_plans` through
`ddos_protection_plan_key`; a direct `ddos_protection_plan_resource_id` remains an
alternative, never an additional writer. Subnets may declare delegations.
Public IP DDoS mode `Enabled` selects IP Protection when no plan is
supplied, or the supplied plan otherwise. `StandardV2` public IPs require
`StandardV2` NAT gateways; they are not supported on load balancers or
Application Gateway. Regional and preview availability still requires verification.
Route tables select sets of reusable `routes` keys; maintenance configurations
select `maintenance_windows` through `window_key`.

VNet address allocation selects either static `address_space` or
`ipam_pool_prefix_allocations` referencing existing Network Manager IPAM pools.
Allocation counts are positive integers in this contract and ARM strings in the
future adapter. No pool or Network Manager is provisioned.
`virtual_network_peerings` describes one pair per distinct VNet pair, reciprocal
by default, with separate directional settings. Subnet peering selects local
and remote subnet keys rather than creating a different Azure resource type.
It requires subscription allowlisting, supported VM generations, and
deployment-time routing/overlap/aggregate-limit checks. Unrendered names can
still conceal alias collisions. [Subnet-peering prerequisites and limitations](https://learn.microsoft.com/en-us/azure/virtual-network/how-to-configure-subnet-peering).

Load-balancer rules and Application Gateway sites select reusable `health_probes`
through `health_probe_key`; Application Gateway does not accept TCP probes.
Gateway `hosted_sites.ingress_mode` selects `private` (default), `public`, or
`both`. Enabled sites require matching entries in the gateway's `listeners` map
and the corresponding private/public frontend configuration. `both` requires a
separate `public_priority` alongside the private rule's `priority`; routing-rule
priorities must remain unique. Gateway-wide and per-site WAF policies are separate.
**APIM is not deployed** and has no input interface.

Public IP ownership is exclusive across NAT gateways, load-balancer frontends,
and Application Gateways. Declared existing associations also reserve an IP;
disabled non-existing consumers do not. Aliases with explicit IP/resource-group
names and subscription scope are compared case-insensitively. Unrendered names
cannot yet be checked for template-induced collisions, and undeclared existing
Azure associations are not discovered. This acyclic cross-service validation
reports conflicts against `application_gateways`, even for NAT/LB-only conflicts.

Root `private_endpoints` entries are reusable service/subresource-to-zone
presets, not endpoint resources. A service's nested `private_endpoints` instances
select `preset_key`, `subnet_key`, optional ASG keys, and endpoint settings.
Private Link zones live in `private_link_dns_zones`; ordinary private zones stay
in `private_dns_zones`. Callers select zone names appropriate to their Azure cloud.
Links on Private Link zones default to `resolution_policy = "NxDomainRedirect"`;
callers may explicitly select `Default`. Ordinary private-zone links use
`Default` only: Azure does not support NXDOMAIN public fallback on arbitrary
private zones. The catalog classification alone does not prove a live
Private Link association. [Azure DNS fallback restriction](https://learn.microsoft.com/en-us/azure/dns/private-dns-fallback).
ASG membership does not itself enable subnet network policies.
Endpoint creation is independent from DNS-zone-group ownership:
`private_dns_zone_group_manage = false` leaves the group to Azure Policy or
another owner without surrendering the endpoint. The preset still identifies the
intended zone. Existing service references cannot request nested endpoint
creation. Changing DNS ownership later requires state-preserving transition
support, not a destructive toggle.

`resource_locks` descriptors contain `enabled` and `kind` (`CanNotDelete` or
`ReadOnly`). Resources select them through `lock_key`; the eventual resource
owner translates to the canonical AVM `lock` interface. Nested service endpoints
inherit the service descriptor unless an endpoint selects an override; selecting
a disabled descriptor opts out of an explicit endpoint lock, not an inherited
Azure ancestor lock. ReadOnly locks can prevent ordinary operations; teardown,
replacement, and update sequencing still need state-backed verification.

Storage child maps use `storage_account_keys` to fan definitions out to managed
accounts; `name` defaults to the child definition's map key. Each account owns its
containers, tables, queues, and file shares through its AVM interface. Existing
account references cannot receive these children. Child-family gates are also
enabled by default and combine with the owning account's gate and per-entry
creation switches. Files billing/kind/tier and
protocol combinations are validated, including provisioned-v2 SSD/HDD profiles.
`azure_files_authentication` profiles configure SMB identity settings only;
external AD account/domain join, SPNs, key synchronization, and ACLs are separate
prerequisites. Files share/authentication inputs are consolidated in
`variables.azure_file_shares.tf`, preserving `storage_file_shares` and
`azure_files_authentication` variable names.

`active_directory_configurations` shares domain-wide metadata with Files and
compute. Files profiles select `active_directory_key`; `storage_sid` remains on
an account-specific authentication profile, not the shared domain. An AD Files
profile or storage SID cannot be attached to multiple accounts, including
through different profile aliases. No domain credentials belong
in these catalogs.

Storage accounts, Key Vaults, VMs, and managed identities expose nested
`role_assignments`: role aliases select `role_definition_id_or_name`, then
`entities` select an existing security-group object GUID or a managed-identity
key. The destination service's AVM module must own the resulting assignments
and translate entities into canonical principal IDs/types. Assignments on a
managed identity grant access **to that identity**, not permissions held by it
on other resources. Existing resource references cannot request assignments.

NSP profiles are root-level `network_security_perimeter_profiles` entries with
an actual perimeter parent key and reusable `access_rule_keys`. Inbound rules
select CIDRs or subscription keys; outbound rules select FQDNs. Storage accounts
and Key Vaults opt in through `network_security_perimeter.profile_key` and
`access_mode` (`Enforced` by default). Opt-in requires
`public_network_access = "SecuredByPerimeter"`; otherwise public access defaults
to `Disabled`. `Learning`/`Audit` are explicit, non-enforcing choices.
The association belongs to the perimeter, so its parent must be managed here,
even when the selected profile itself is an unmanaged reference. Eligibility,
region, authentication, and identity prerequisites remain deployment checks.

### Compute disks and guest operations

OS disks default to `Premium_ZRS`; callers must explicitly override it where
unsupported or where an LRS latency/cost trade-off is intentional. ZRS protects
disk replicas; it does not itself fail over the VM. OS/data disk import/export
defaults are `public_network_access = "Disabled"` and
`network_access_policy = "DenyAll"`. These settings do not govern attached-VM
disk I/O. Private import/export requires an existing Disk Access resource and
verified disk-owner support; these are not inline VM/VMSS managedDisk fields.
[Disk redundancy trade-offs](https://learn.microsoft.com/en-us/azure/virtual-machines/disks-redundancy).

`data_disk_sets` are templates instantiated independently per VM or VMSS
instance, not a shared writable disk. `logical_volumes` selects a disk set and
Linux LVM or Windows Storage Spaces settings. A striped volume requires at
least two disks and adds performance, not redundancy. Selected sets cannot reuse
LUNs, mount points/drive letters, or volume-group/pool names on one target.
Guest initialization defaults **off**; any future initialization must be
explicitly enabled, idempotent, and limited to verified empty module-created
disks. Existing disks/filesystems and unrelated LUNs must never be formatted.

`virtual_machine_extensions` models the native Windows AD-domain-join extension
with versioned Key Vault protected-settings references. Linux AD joining and
other required guest operations use separate `deployment_scripts` descriptors,
not Custom Script Extension. Scripts select a user-assigned identity, a pinned
artifact/digest, target OS, runtime, cleanup/retention controls, and optional
shared AD/credential references. Credentials are retrieved at runtime, never
read into Terraform state. One target cannot select competing AD-join writers.

Azure Deployment Scripts run in containers, **not inside the target VM**.
Any guest work needs explicit orchestration, such as an authorized Run Command,
and must not mutate unmanaged machines. Artifact verification, private-network
access, RBAC, secret handling, idempotence, and failure propagation require a
verified owner implementation. A VMSS deployment-time script addresses current
instances only; automatic future-instance enrollment and convergence are
**not** provided by this draft.
[Deployment-script execution model](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/deployment-script-develop).

Draft input changes include replacing the storage/Key Vault public-access
boolean with the `public_network_access` enum, moving NSP profiles/rules out of
perimeters, and replacing Files' embedded domain metadata with a shared domain
key plus account-specific SID. These are unreleased input-contract changes,
not state migrations.

### Draft boundaries

The input validations cover subscription GUIDs, ownership flag combinations,
parent/name identities, DDoS ARM ID types, selected SKU/protocol combinations,
reusable keys, RBAC entity selectors, listener exposure, and public-IP ownership
conflicts. They do **not** establish deployment readiness or discover Azure/Entra
objects. Complete field, transitive key-availability, subscription, naming,
regional SKU, and association checks remain part of future resource composition.
In particular, key presence alone does not prove availability, and a syntactically
valid group GUID does not prove that the group exists in the correct tenant.

These are pattern-level relationship schemas, not copies of the canonical AVM
resource-module extension interfaces. Diagnostic settings,
customer-managed keys, complete service options, and complete WAF rules are not
drafted here yet. Lock/credential-reference contracts are drafted, but their
adapters, secure delivery, guest execution, and ownership must still be
implemented against verified downstream AVM support. No passwords,
private keys, or certificate contents belong in these catalogs.
