variable "project_id" {
  type = string
}

variable "notification_channel_name" {
  description = "Display name of the notification channel (created in 1-bootstrap). null = alerts only in the console"
  type        = string
  default     = null
}

variable "alert_groups" {
  description = "Alert pack => list of alert definitions (fields in locals.tf)"
  type        = any
  default     = {}
}

variable "alert_overrides" {
  description = "Alert name => fields to override, e.g. { \"Cloud SQL CPU above 80%\" = { threshold = 0.9 } }"
  type        = any
  default     = {}
}

variable "dashboards" {
  description = "Dashboard key => Cloud Monitoring dashboard JSON"
  type        = map(string)
  default     = {}
}

variable "labels" {
  type    = map(string)
  default = {}
}
