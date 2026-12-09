variable "project_id" {
  type = string
}

variable "gcp_service_account" {
  description = "Email of the GCP SA the pods act as"
  type        = string
}

variable "kubernetes_service_accounts" {
  description = "Kubernetes SAs allowed to act as it: namespace/name"
  type        = list(string)

  validation {
    condition     = alltrue([for ksa in var.kubernetes_service_accounts : can(regex("^[a-z0-9-]+/[a-z0-9-]+$", ksa))])
    error_message = "Each entry must be namespace/name."
  }
}
