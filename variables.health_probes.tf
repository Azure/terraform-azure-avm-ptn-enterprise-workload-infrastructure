variable "health_probes" {
  type = map(object({
    port                = number
    protocol            = string
    host                = optional(string, "")
    interval_seconds    = optional(number, 30)
    request_path        = optional(string, "")
    timeout_seconds     = optional(number, 10)
    unhealthy_threshold = optional(number, 3)
    status_codes        = optional(set(string), ["200-399"])
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable health probes referenced by load-balancer rules and Application Gateway hosted sites through health_probe_key.
protocol accepts Tcp, Http, or Https; Application Gateway accepts only Http/Https. HTTP probes require an absolute request_path.
port is 1-65535. interval_seconds and timeout_seconds are integer seconds; timeout must be less than interval. unhealthy_threshold is an integer from 1 to 20.
host and status_codes describe Application Gateway HTTP probing; load balancers do not consume them. This is a pattern-level profile, not a separately created resource.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.health_probes : value == null ? false :
      value.port == null || value.protocol == null ? false :
      trimspace(key) != "" && contains(["Tcp", "Http", "Https"], value.protocol) &&
      floor(value.port) == value.port && value.port >= 1 && value.port <= 65535 &&
      floor(value.interval_seconds) == value.interval_seconds && value.interval_seconds >= 5 && value.interval_seconds <= 86400 &&
      floor(value.timeout_seconds) == value.timeout_seconds && value.timeout_seconds >= 1 && value.timeout_seconds < value.interval_seconds &&
      floor(value.unhealthy_threshold) == value.unhealthy_threshold && value.unhealthy_threshold >= 1 && value.unhealthy_threshold <= 20 &&
      (value.protocol == "Tcp" ? value.request_path == "" : startswith(value.request_path, "/")) &&
      length(value.status_codes) > 0 && alltrue([for code in value.status_codes :
        can(regex("^[1-5][0-9]{2}(-[1-5][0-9]{2})?$", code)) ?
      (length(split("-", code)) == 1 ? true : tonumber(split("-", code)[0]) <= tonumber(split("-", code)[1])) : false])
    ])
    error_message = "Health probes require valid protocol/port/path, integer intervals/thresholds, timeout less than interval, and HTTP status codes or ranges."
  }
}
