# Cloud Monitoring alert policies and dashboards from data: alert packs
# (alerts/<pack>.hcl) and dashboard JSON (dashboards/*.json), passed in by the
# unit. The module knows nothing about specific alerts.
#
# Packs cover the whole project by resource type: a new instance gets the
# alerts as soon as it exists.

data "google_monitoring_notification_channel" "this" {
  count = var.notification_channel_name == null ? 0 : 1

  project      = var.project_id
  display_name = var.notification_channel_name
}

resource "google_monitoring_alert_policy" "this" {
  for_each = local.rules

  project      = var.project_id
  display_name = each.value.name
  severity     = each.value.priority
  enabled      = !each.value.is_paused
  combiner     = "OR"

  conditions {
    display_name = each.value.name

    condition_threshold {
      filter = join(" AND ", compact([
        "resource.type = \"${each.value.resource_type}\"",
        "metric.type = \"${each.value.metric_type}\"",
        each.value.filter,
      ]))
      comparison      = local.operator_map[each.value.operator]
      threshold_value = each.value.threshold
      duration        = each.value.duration

      aggregations {
        alignment_period     = each.value.alignment_period
        per_series_aligner   = each.value.per_series_aligner
        cross_series_reducer = each.value.cross_series_reducer
        group_by_fields      = each.value.group_bys
      }

      trigger {
        count = 1
      }
    }
  }

  documentation {
    mime_type = "text/markdown"
    content   = each.value.summary
  }

  alert_strategy {
    auto_close = each.value.auto_close
  }

  notification_channels = [for c in data.google_monitoring_notification_channel.this : c.name]

  user_labels = merge(var.labels, {
    alert_pack = replace(each.value.pack, "/", "-")
  })
}

resource "google_monitoring_dashboard" "this" {
  for_each = var.dashboards

  project        = var.project_id
  dashboard_json = each.value
}
