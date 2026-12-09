# Two Terraform service accounts, used by CI (via WIF) and by people
# (via impersonation), so permissions are the same locally and in CI.
#   terraform-plan  - read-only, for plan on any PR
#   terraform-apply - changes; only Production environment jobs or admins

resource "google_service_account" "plan" {
  account_id   = "terraform-plan"
  display_name = "Terraform plan (read-only)"

  depends_on = [google_project_service.apis]
}

resource "google_service_account" "apply" {
  account_id   = "terraform-apply"
  display_name = "Terraform apply"

  depends_on = [google_project_service.apis]
}

# --- Project roles ------------------------------------------------------

resource "google_project_iam_member" "plan" {
  for_each = toset(var.plan_roles)

  project = var.project
  role    = each.value
  member  = "serviceAccount:${google_service_account.plan.email}"
}

# Refresh of google_redis_instance reads the AUTH string (auth_string is a
# computed attribute), and no predefined read-only role has that permission.
# A custom role with exactly it, instead of redis.admin for a read-only SA.
resource "google_project_iam_custom_role" "plan_extra" {
  role_id     = "terraformPlanExtra"
  title       = "Terraform plan: reads that viewer lacks"
  permissions = ["redis.instances.getAuthString"]
}

resource "google_project_iam_member" "plan_extra" {
  project = var.project
  role    = google_project_iam_custom_role.plan_extra.id
  member  = "serviceAccount:${google_service_account.plan.email}"
}

resource "google_project_iam_member" "apply" {
  for_each = toset(var.apply_roles)

  project = var.project
  role    = each.value
  member  = "serviceAccount:${google_service_account.apply.email}"
}

# --- Impersonation for people -----------------------------------------
# A person signs in to gcloud with their own account and Terraform exchanges
# that token for a one-hour SA token. The person has no direct project roles.

resource "google_service_account_iam_member" "plan_impersonators" {
  for_each = toset(var.plan_impersonators)

  service_account_id = google_service_account.plan.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = each.value
}

resource "google_service_account_iam_member" "apply_impersonators" {
  for_each = toset(var.apply_impersonators)

  service_account_id = google_service_account.apply.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = each.value
}
