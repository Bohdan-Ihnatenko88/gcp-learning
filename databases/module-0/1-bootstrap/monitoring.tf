# Notification channel for database alerts. Created here, not in the
# module-7 stack, so the address stays in the gitignored terraform.tfvars.
# The stack finds it by display name "db-alerts".

resource "google_monitoring_notification_channel" "db_alerts" {
  count = var.alert_email == null ? 0 : 1

  display_name = "db-alerts"
  type         = "email"
  labels = {
    email_address = var.alert_email
  }

  depends_on = [google_project_service.apis]
}
