# Service accounts of workloads that need project roles. Created here, not in
# the stacks: terraform-apply cannot change project IAM (no projectIamAdmin),
# and Cloud SQL roles exist only at project level.

# --- db-bastion: VM for connecting to databases ---------------------------
# Runs the Cloud SQL Auth Proxy and signs in to Postgres / AlloyDB as an IAM user.
# Redis AUTH and Spanner access are granted on the resources in their modules.

resource "google_service_account" "db_bastion" {
  account_id   = "db-bastion"
  display_name = "Database bastion VM"

  depends_on = [google_project_service.apis]
}

resource "google_project_iam_member" "db_bastion" {
  for_each = toset([
    "roles/cloudsql.client",       # connect through the Auth Proxy
    "roles/cloudsql.instanceUser", # IAM database authentication
    "roles/alloydb.client",        # AlloyDB connections
    "roles/alloydb.databaseUser",  # AlloyDB IAM database authentication
    "roles/serviceusage.serviceUsageConsumer",
    "roles/datastore.user",    # Firestore reads and writes (no per-database IAM)
    "roles/logging.logWriter", # VM logs to Cloud Logging
    "roles/monitoring.metricWriter",
  ])

  project = var.project
  role    = each.value
  member  = "serviceAccount:${google_service_account.db_bastion.email}"
}

# --- People who connect to databases through the bastion ------------------

resource "google_project_iam_member" "db_operators" {
  for_each = {
    for pair in setproduct(var.db_operators, [
      "roles/iap.tunnelResourceAccessor", # SSH through IAP, no external IP
      "roles/compute.osLogin",            # sign in with the Google account, no sudo
      "roles/compute.viewer",             # gcloud compute ssh looks up the VM
    ]) : "${pair[0]} ${pair[1]}" => { member = pair[0], role = pair[1] }
  }

  project = var.project
  role    = each.value.role
  member  = each.value.member
}

# OS Login on a VM with an attached SA also requires actAs on that SA
resource "google_service_account_iam_member" "db_operators_bastion_user" {
  for_each = toset(var.db_operators)

  service_account_id = google_service_account.db_bastion.name
  role               = "roles/iam.serviceAccountUser"
  member             = each.value
}

# --- learning-app: the application in GKE (module-4) ----------------------
# Pods act as this SA through Workload Identity (stack module-4/workload-identity).
# Signs in to Cloud SQL as an IAM user, reads only the secrets granted on them.

resource "google_service_account" "app" {
  account_id   = "learning-app"
  display_name = "Course application in GKE"

  depends_on = [google_project_service.apis]
}

resource "google_project_iam_member" "app" {
  for_each = toset([
    "roles/cloudsql.client",       # Auth Proxy sidecar
    "roles/cloudsql.instanceUser", # IAM database authentication
  ])

  project = var.project
  role    = each.value
  member  = "serviceAccount:${google_service_account.app.email}"
}

# --- gke-nodes: SA of GKE nodes --------------------------------------------
# Instead of the Compute default SA, which has Editor on the project. Nodes only
# write logs and metrics and pull images; pods get their own SA via Workload Identity.

resource "google_service_account" "gke_nodes" {
  account_id   = "gke-nodes"
  display_name = "GKE nodes"

  depends_on = [google_project_service.apis]
}

resource "google_project_iam_member" "gke_nodes" {
  for_each = toset([
    "roles/container.defaultNodeServiceAccount", # logs, metrics, autoscaling
    "roles/artifactregistry.reader",             # pull images from Artifact Registry
  ])

  project = var.project
  role    = each.value
  member  = "serviceAccount:${google_service_account.gke_nodes.email}"
}

# --- pg-exporter: postgres_exporter in GKE (module-7) ---------------------
# Signs in to Cloud SQL as an IAM user through the Auth Proxy; in the database
# it has only pg_monitor (databases/module-7/sql).

resource "google_service_account" "pg_exporter" {
  account_id   = "pg-exporter"
  display_name = "postgres_exporter in GKE"

  depends_on = [google_project_service.apis]
}

resource "google_project_iam_member" "pg_exporter" {
  for_each = toset([
    "roles/cloudsql.client",
    "roles/cloudsql.instanceUser",
  ])

  project = var.project
  role    = each.value
  member  = "serviceAccount:${google_service_account.pg_exporter.email}"
}

# --- grafana: Grafana in GKE (module-7) ------------------------------------
# Reads Cloud Monitoring metrics (Cloud SQL, Redis, Managed Prometheus) through
# Workload Identity, no key file in the data source.

resource "google_service_account" "grafana" {
  account_id   = "grafana"
  display_name = "Grafana in GKE"

  depends_on = [google_project_service.apis]
}

resource "google_project_iam_member" "grafana" {
  project = var.project
  role    = "roles/monitoring.viewer"
  member  = "serviceAccount:${google_service_account.grafana.email}"
}
