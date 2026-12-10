output "alert_policies" {
  value = { for k, p in google_monitoring_alert_policy.this : k => p.name }
}

output "dashboards" {
  value = { for k, d in google_monitoring_dashboard.this : k => d.id }
}
