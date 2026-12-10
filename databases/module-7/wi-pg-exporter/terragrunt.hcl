include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  # The workload pool exists only while a cluster exists: on and off together
  # with module-4/gke
  deploy = true
}

exclude {
  if      = !local.deploy
  actions = ["all"]
}

terraform {
  source = "${get_repo_root()}/modules/workload-identity"
}

dependencies {
  paths = ["../../module-4/gke"]
}

inputs = {
  # Created in module-0/1-bootstrap
  gcp_service_account = "pg-exporter@${include.root.locals.project}.iam.gserviceaccount.com"

  # Namespace/name of the Kubernetes SA in k8s/module-7
  kubernetes_service_accounts = ["monitoring/pg-exporter"]
}
