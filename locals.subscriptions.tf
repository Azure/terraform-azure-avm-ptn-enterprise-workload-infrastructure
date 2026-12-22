locals {
  resolved_subscriptions = {
    for key, id in var.subscriptions : key => {
      subscription_id     = lower(id)
      planned_resource_id = "/subscriptions/${lower(id)}"
    } if id != null
  }
}
