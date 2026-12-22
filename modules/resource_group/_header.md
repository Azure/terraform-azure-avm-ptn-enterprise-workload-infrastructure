# Subscription-scoped resource group bridge

Temporary, internal AzAPI implementation used until the published resource-group
AVM accepts `parent_id`. It is not a separately published AVM. The caller owns
cardinality and supplies the existing subscription scope explicitly.

The module owns one resource group. Pattern telemetry is owned by the parent.
The parent composes the separate `resource_lock` helper after managed descendants
exist; placing that dependency inside this creation call would introduce a cycle.

ReadOnly locks require a staged unlock before descendant updates. Destroy and
replacement behavior, including lock-removal eventual consistency, still needs
real-Azure verification. Replacing this bridge with an AVM call will require
explicit state-address migration; changing the source alone is not proof of
state preservation.
