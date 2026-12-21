variable "maintenance_windows" {
  type = map(object({
    duration             = string
    recur_every          = string
    start_date_time      = string
    time_zone            = string
    expiration_date_time = optional(string, "")
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Draft reusable maintenance schedules selected through maintenance_configurations[*].window_key.
start_date_time and optional expiration_date_time use Azure Maintenance local wall-clock syntax YYYY-MM-DD HH:mm, interpreted in time_zone.
duration uses HH:mm, from 00:01 through 23:59. The consuming maintenance configuration validates scope-specific bounds (InGuestPatch 01:30-03:55, Host at least 02:00, OSImage at least 05:00).
recur_every uses Azure Maintenance recurrence syntax; time_zone uses an Azure-supported time-zone name.
This draft validates date/duration syntax and chronological order, not Azure's complete recurrence grammar, DST behavior, or time-zone catalog.
DESCRIPTION

  validation {
    condition = alltrue([
      for key, value in var.maintenance_windows : value == null ? false :
      value.duration == null || value.recur_every == null || value.start_date_time == null || value.time_zone == null ? false :
      trimspace(key) != "" && trimspace(value.recur_every) != "" && trimspace(value.time_zone) != "" &&
      can(formatdate("YYYY", "${replace(value.start_date_time, " ", "T")}:00Z")) &&
      can(regex("^\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2}$", value.start_date_time)) &&
      (can(regex("^[0-9]{2}:[0-5][0-9]$", value.duration)) ? (
        tonumber(substr(value.duration, 0, 2)) * 60 + tonumber(substr(value.duration, 3, 2)) >= 1 &&
        tonumber(substr(value.duration, 0, 2)) * 60 + tonumber(substr(value.duration, 3, 2)) <= 1439
      ) : false) &&
      (value.expiration_date_time == "" ? true :
        can(regex("^\\d{4}-\\d{2}-\\d{2} \\d{2}:\\d{2}$", value.expiration_date_time)) &&
        can(timecmp("${replace(value.expiration_date_time, " ", "T")}:00Z", "${replace(value.start_date_time, " ", "T")}:00Z")) ?
      timecmp("${replace(value.expiration_date_time, " ", "T")}:00Z", "${replace(value.start_date_time, " ", "T")}:00Z") > 0 : false)
    ])
    error_message = "Maintenance windows require valid local dates, optional expiration after start, a 00:01-23:59 duration, and non-empty recurrence/time zone."
  }
}
