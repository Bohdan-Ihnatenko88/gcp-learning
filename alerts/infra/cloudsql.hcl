# Cloud SQL for PostgreSQL. Built-in metrics, nothing to install.
# Fields and defaults: modules/db-monitoring/locals.tf. summary is the runbook,
# it goes into the alert email and the incident.
#
# Connections against max_connections are generated per instance in the unit
# (databases/module-7/monitoring), the limit depends on the tier.

locals {
  definitions = [
    {
      name               = "Cloud SQL instance is down"
      priority           = "CRITICAL"
      resource_type      = "cloudsql_database"
      metric_type        = "cloudsql.googleapis.com/database/up"
      per_series_aligner = "ALIGN_MIN"
      operator           = "<"
      threshold          = 1
      duration           = "300s"
      summary            = "The instance does not answer. Check the instance state and operations in the console (maintenance, failover, out of disk). REGIONAL instances fail over by themselves within a minute or two."
    },
    {
      name               = "Cloud SQL CPU above 80%"
      priority           = "WARNING"
      resource_type      = "cloudsql_database"
      metric_type        = "cloudsql.googleapis.com/database/cpu/utilization"
      per_series_aligner = "ALIGN_MEAN"
      threshold          = 0.8
      duration           = "600s"
      summary            = "Find the heavy queries in Query Insights (top by total time). Usually a missing index or a new query; scaling the tier is the last resort."
    },
    {
      name               = "Cloud SQL memory above 90%"
      priority           = "WARNING"
      resource_type      = "cloudsql_database"
      metric_type        = "cloudsql.googleapis.com/database/memory/utilization"
      per_series_aligner = "ALIGN_MEAN"
      threshold          = 0.9
      duration           = "600s"
      summary            = "Too many connections (each takes work_mem) or a too small tier. Check connections on the dashboard and the connection pools of the applications."
    },
    {
      name               = "Cloud SQL disk above 85%"
      priority           = "WARNING"
      resource_type      = "cloudsql_database"
      metric_type        = "cloudsql.googleapis.com/database/disk/utilization"
      per_series_aligner = "ALIGN_MAX"
      alignment_period   = "300s"
      threshold          = 0.85
      summary            = "Autoresize grows the disk, it never shrinks back. Check what grows: table bloat (dead tuples on the dashboard), temp files, WAL held by a replication slot."
    },
    {
      name               = "Postgres transaction ID utilization above 50%"
      priority           = "ERROR"
      resource_type      = "cloudsql_database"
      metric_type        = "cloudsql.googleapis.com/database/postgresql/transaction_id_utilization"
      per_series_aligner = "ALIGN_MAX"
      alignment_period   = "300s"
      threshold          = 0.5
      summary            = "Autovacuum does not freeze old rows: near 100% Postgres stops accepting writes (wraparound). Look for long transactions (oldest transaction age on the dashboard) and VACUUM FREEZE the oldest tables: SELECT relname, age(relfrozenxid) FROM pg_class ORDER BY 2 DESC."
    },
    {
      name               = "Postgres deadlocks"
      priority           = "WARNING"
      resource_type      = "cloudsql_database"
      metric_type        = "cloudsql.googleapis.com/database/postgresql/deadlock_count"
      per_series_aligner = "ALIGN_SUM"
      alignment_period   = "300s"
      threshold          = 0
      summary            = "Two transactions lock the same rows in a different order. The log (log_lock_waits is on) shows both queries; fix the order of updates in the application."
    },
    {
      name               = "Cloud SQL replica lag above 60s"
      priority           = "ERROR"
      resource_type      = "cloudsql_database"
      metric_type        = "cloudsql.googleapis.com/database/replication/replica_lag"
      per_series_aligner = "ALIGN_MAX"
      threshold          = 60
      duration           = "300s"
      summary            = "Reads from the replica return stale data. Causes: a long query on the replica, heavy writes on the primary, a too small replica tier."
    },
  ]
}
