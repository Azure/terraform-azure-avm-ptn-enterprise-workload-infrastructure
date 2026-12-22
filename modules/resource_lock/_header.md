# Foundation management lock

Internal AzAPI extension-resource helper for the resource-group bridge and
subnets, whose published owner interface does not expose a lock. VNet locks stay
with the VNet AVM. This is not a separately published AVM resource module.

The parent scope is intentionally polymorphic: the TFRMFR1 extension-resource
exception permits the generic ARM-scope check instead of type-specific parsing.
Cardinality and descriptor selection belong to the caller.

Group locks wait for the selected VNet and subnet output IDs. Keeping these
locks outside the group-creation call prevents circular dependencies. No
unrelated subscription branch is an explicit prerequisite.

ReadOnly locks require staged unlocking before updates. Real-Azure lock removal,
replacement and eventual-consistency behavior has not been verified.
Pattern telemetry belongs to the calling root.
