# AlloyDB for PostgreSQL: a cluster (shared distributed storage, backups) with a
# primary instance for reads and writes and an optional read pool. Private IP
# through Private Service Access only, TLS required, IAM database login.

resource "google_alloydb_cluster" "this" {
  project          = var.project_id
  cluster_id       = var.name
  location         = var.region
  database_version = var.database_version
  labels           = var.labels

  deletion_protection = var.deletion_protection

  network_config {
    network            = var.network_id
    allocated_ip_range = var.allocated_ip_range
  }

  # Break-glass user. Password is never in state, see google_secret_manager_secret_version below
  initial_user {
    user                = "postgres"
    password_wo         = ephemeral.random_password.admin.result
    password_wo_version = var.admin_password_version
  }

  # Daily backups, kept by count
  automated_backup_policy {
    enabled       = true
    location      = var.region
    backup_window = "3600s"
    labels        = var.labels

    weekly_schedule {
      days_of_week = ["MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY", "SUNDAY"]
      start_times {
        hours = 2 # UTC
      }
    }

    quantity_based_retention {
      count = var.backup_retention_count
    }
  }

  # Point-in-time recovery from the write-ahead log
  continuous_backup_config {
    enabled              = true
    recovery_window_days = var.pitr_window_days
  }

  maintenance_update_policy {
    maintenance_windows {
      day = "SUNDAY"
      start_time {
        hours = 3 # UTC
      }
    }
  }
}

resource "google_alloydb_instance" "primary" {
  cluster       = google_alloydb_cluster.this.name
  instance_id   = "${var.name}-primary"
  instance_type = "PRIMARY"
  labels        = var.labels

  # REGIONAL = standby in another zone with automatic failover
  availability_type = var.availability_type

  machine_config {
    cpu_count = var.primary_cpu_count
  }

  database_flags = merge({
    # People and applications sign in with IAM, not with passwords
    "alloydb.iam_authentication" = "on"
  }, var.database_flags)

  client_connection_config {
    ssl_config {
      ssl_mode = "ENCRYPTED_ONLY"
    }
  }

  query_insights_config {
    query_plans_per_minute  = 5 # API default, set so plan shows no diff
    query_string_length     = 1024
    record_application_tags = true
    record_client_address   = true
  }
}

# Read-only nodes behind one IP. Applications send read traffic here.
resource "google_alloydb_instance" "read_pool" {
  count = var.read_pool_node_count > 0 ? 1 : 0

  cluster       = google_alloydb_cluster.this.name
  instance_id   = "${var.name}-read-pool"
  instance_type = "READ_POOL"
  labels        = var.labels

  read_pool_config {
    node_count = var.read_pool_node_count
  }

  machine_config {
    cpu_count = var.read_pool_cpu_count
  }

  database_flags = merge({ "alloydb.iam_authentication" = "on" }, var.database_flags)

  client_connection_config {
    ssl_config {
      ssl_mode = "ENCRYPTED_ONLY"
    }
  }

  # A read pool can only be created after the primary
  depends_on = [google_alloydb_instance.primary]
}

# --- Break-glass postgres password -----------------------------------------
# Generated on every run but sent write-only to AlloyDB and Secret Manager, so
# it is never stored in state. To rotate, bump admin_password_version.

ephemeral "random_password" "admin" {
  length           = 32
  special          = true
  min_special      = 2
  override_special = "-_.~"
}

resource "google_secret_manager_secret" "admin_password" {
  project   = var.project_id
  secret_id = "${var.name}-postgres-password"
  labels    = var.labels

  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }
}

resource "google_secret_manager_secret_version" "admin_password" {
  secret = google_secret_manager_secret.admin_password.id

  secret_data_wo         = ephemeral.random_password.admin.result
  secret_data_wo_version = var.admin_password_version
}

# --- IAM database users -----------------------------------------------------
# user:alice@example.com -> alice@example.com, serviceAccount:app@p.iam.gserviceaccount.com -> app@p.iam.
# They also need roles/alloydb.client and roles/alloydb.databaseUser (granted in bootstrap).
# Table grants are done in SQL / migrations.

resource "google_alloydb_user" "iam" {
  for_each = toset(var.iam_users)

  cluster   = google_alloydb_cluster.this.name
  user_id   = startswith(each.value, "serviceAccount:") ? trimsuffix(trimprefix(each.value, "serviceAccount:"), ".gserviceaccount.com") : trimprefix(each.value, "user:")
  user_type = "ALLOYDB_IAM_USER"

  # AlloyDB adds the system role alloydbiamuser to every IAM user and refuses to
  # revoke it. Grants inside the database belong to SQL migrations, not here.
  lifecycle {
    ignore_changes = [database_roles]
  }

  depends_on = [google_alloydb_instance.primary]
}
