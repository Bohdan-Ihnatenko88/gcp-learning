include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

terraform {
  source = "${get_repo_root()}/modules/db-monitoring"
}

# Alerts on Cloud SQL metrics; ordering only, no outputs are read
dependencies {
  paths = ["../../module-2/cloud-sql-postgres"]
}

locals {
  alerts_dir     = "${get_repo_root()}/alerts"
  dashboards_dir = "${get_repo_root()}/dashboards"

  # All alert packs: key is the path, value is the parsed alerts/<pack>.hcl
  all_alerts = {
    "infra/cloudsql" = read_terragrunt_config("${local.alerts_dir}/infra/cloudsql.hcl")
    "infra/redis"    = read_terragrunt_config("${local.alerts_dir}/infra/redis.hcl")
    "infra/alloydb"  = read_terragrunt_config("${local.alerts_dir}/infra/alloydb.hcl")
    "infra/gke"      = read_terragrunt_config("${local.alerts_dir}/infra/gke.hcl")
  }

  # Packs to deploy. Removing one deletes its policies.
  enabled_alerts = keys(local.all_alerts)

  # Connections against max_connections, one rule per instance: the limit
  # depends on the tier (db-f1-micro: 25) or the max_connections flag.
  cloudsql_max_connections = {
    learning-pg = 25
  }

  connection_rules = [
    for instance, max in local.cloudsql_max_connections : {
      name                 = "Cloud SQL ${instance}: connections above 80% of max_connections"
      priority             = "ERROR"
      resource_type        = "cloudsql_database"
      metric_type          = "cloudsql.googleapis.com/database/postgresql/num_backends"
      filter               = "resource.labels.database_id = \"${include.root.locals.project}:${instance}\""
      per_series_aligner   = "ALIGN_MAX"
      cross_series_reducer = "REDUCE_SUM" # num_backends is per database, the limit is per instance
      group_bys            = ["resource.label.database_id"]
      threshold            = floor(max * 0.8)
      duration             = "300s"
      summary              = "New connections soon get \"too many clients\" (limit ${max}). Who holds them: SELECT usename, application_name, state, count(*) FROM pg_stat_activity GROUP BY 1, 2, 3 ORDER BY 4 DESC. Usually an application pool that is too large or leaks connections (HikariCP active/pending)."
    }
  ]

  alert_groups = merge(
    { for k, v in local.all_alerts : k => v.locals.definitions if contains(local.enabled_alerts, k) },
    { "infra/cloudsql-connections" = local.connection_rules },
  )
}

inputs = {
  # Created in module-0/1-bootstrap from alert_email (gitignored tfvars)
  notification_channel_name = "db-alerts"

  alert_groups = local.alert_groups

  # Per-alert tuning without touching the packs, e.g.
  #   "Cloud SQL CPU above 80%" = { threshold = 0.9, duration = "900s" }
  #   "GKE container restarting" = { is_paused = true }
  alert_overrides = {}

  dashboards = {
    postgres_health = file("${local.dashboards_dir}/postgres-health.json")
  }

  labels = {
    course = "databases"
    module = "module-7"
  }
}
