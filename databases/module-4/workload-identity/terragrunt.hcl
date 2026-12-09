include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  # The workload pool PROJECT.svc.id.goog exists only while a cluster exists,
  # so this stack is on and off together with ../gke
  deploy = false
}

exclude {
  if      = !local.deploy
  actions = ["all"]
}

terraform {
  source = "${get_repo_root()}/modules/workload-identity"
}

dependencies {
  paths = ["../gke"]
}

inputs = {
  # Created in module-0/1-bootstrap: Cloud SQL IAM login, Redis AUTH secret
  gcp_service_account = "learning-app@${include.root.locals.project}.iam.gserviceaccount.com"

  # Namespace/name of the Kubernetes SA in k8s/module-4/app.yaml
  kubernetes_service_accounts = ["app/app"]
}
