# Just-in-time access with Privileged Access Manager.
#
# Nobody holds admin roles on databases permanently. A db_operator requests a
# role from the entitlement with a justification, for up to jit_max_duration;
# PAM grants it, then removes it. Every request is in the audit log.
#
#   gcloud pam grants create --entitlement=db-admin --location=global \
#     --project=PROJECT --requested-duration=1800s --justification="INC-123: failover"

# PAM setup: PAM grants and revokes roles through the organization-level
# service agent service-org-ORG_NUMBER@gcp-sa-pam, which needs its role on the
# resource. PAM works only for projects inside an organization: a standalone
# project (no organization) gets "PAM has not been enabled ... SETUP_INCOMPLETE".
# Hence the switch pam_org_number: null = no PAM (see README for the fallback).
resource "google_project_iam_member" "pam_service_agent" {
  count = var.pam_org_number == null ? 0 : 1

  project = var.project
  role    = "roles/privilegedaccessmanager.serviceAgent"
  member  = "serviceAccount:service-org-${var.pam_org_number}@gcp-sa-pam.iam.gserviceaccount.com"
}

resource "google_privileged_access_manager_entitlement" "db_admin" {
  count = var.pam_org_number != null && length(var.db_operators) > 0 ? 1 : 0

  entitlement_id       = "db-admin"
  parent               = "projects/${var.project}"
  location             = "global"
  max_request_duration = var.jit_max_duration

  eligible_users {
    principals = var.db_operators
  }

  privileged_access {
    gcp_iam_access {
      resource_type = "cloudresourcemanager.googleapis.com/Project"
      resource      = "//cloudresourcemanager.googleapis.com/projects/${var.project}"

      dynamic "role_bindings" {
        for_each = var.jit_roles
        content {
          role = role_bindings.value
        }
      }
    }
  }

  requester_justification_config {
    unstructured {}
  }

  # Production: a second person approves. Without approvers the requester
  # activates the grant alone, which still leaves an audit trail.
  dynamic "approval_workflow" {
    for_each = length(var.jit_approvers) > 0 ? [1] : []
    content {
      manual_approvals {
        require_approver_justification = true
        steps {
          approvals_needed = 1
          approvers {
            principals = var.jit_approvers
          }
        }
      }
    }
  }

  depends_on = [google_project_iam_member.pam_service_agent]
}
