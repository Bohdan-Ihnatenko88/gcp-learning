# Cloud Spanner instance and one database. Spanner is reached through Google
# APIs (Private Google Access from the VPC), not through PSA.

resource "google_spanner_instance" "this" {
  project      = var.project_id
  name         = var.name
  display_name = var.name
  config       = var.instance_config
  labels       = var.labels

  # FREE_INSTANCE: 90-day free trial, 10 GB, no SLA, one per project
  instance_type = var.instance_type
  edition       = var.instance_type == "PROVISIONED" ? var.edition : null

  # Capacity scales with load between min and max processing units (1 node = 1000 PU)
  dynamic "autoscaling_config" {
    for_each = var.instance_type == "PROVISIONED" ? [1] : []
    content {
      autoscaling_limits {
        min_processing_units = var.min_processing_units
        max_processing_units = var.max_processing_units
      }
      autoscaling_targets {
        high_priority_cpu_utilization_percent = 65
        storage_utilization_percent           = 90
      }
    }
  }

  # Refuse destroy while databases exist
  force_destroy = false
}

resource "google_spanner_database" "this" {
  project  = var.project_id
  instance = google_spanner_instance.this.name
  name     = var.database_name

  database_dialect = "GOOGLE_STANDARD_SQL"

  # PITR window: read or restore data as of any moment inside it
  version_retention_period = var.version_retention_period

  # Schema for the course exercise. In production, DDL lives in migrations
  # (Liquibase / Flyway / wrench), and Terraform creates an empty database.
  ddl = var.ddl

  deletion_protection    = var.deletion_protection # Terraform refuses destroy
  enable_drop_protection = var.deletion_protection # the API refuses DROP DATABASE
}

resource "google_spanner_database_iam_member" "users" {
  for_each = toset(var.database_users)

  project  = var.project_id
  instance = google_spanner_instance.this.name
  database = google_spanner_database.this.name
  role     = "roles/spanner.databaseUser"
  member   = each.value
}
