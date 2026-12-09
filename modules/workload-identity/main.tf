# Workload Identity: lets a Kubernetes service account act as a GCP service
# account. The pod gets a short-lived token from the GKE metadata server; there
# are no keys to store, leak or rotate.

locals {
  # One binding per KSA: "namespace/name"
  members = {
    for ksa in var.kubernetes_service_accounts :
    ksa => "serviceAccount:${var.project_id}.svc.id.goog[${ksa}]"
  }
}

resource "google_service_account_iam_member" "this" {
  for_each = local.members

  service_account_id = "projects/${var.project_id}/serviceAccounts/${var.gcp_service_account}"
  role               = "roles/iam.workloadIdentityUser"
  member             = each.value
}
