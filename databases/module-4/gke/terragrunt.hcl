include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  # Paid while it exists: the Autopilot cluster fee is covered by the GKE free
  # tier (one cluster per billing account), pods are billed by their requests.
  # Set to true in a PR for a practice session; see README "Turning a database on and off".
  deploy = false
}

# Leaves this stack out of `terragrunt run --all` (CI plan and apply) while deploy = false
exclude {
  if      = !local.deploy
  actions = ["all"]
}

terraform {
  source = "${get_repo_root()}/modules/gke-autopilot"
}

dependency "network" {
  config_path = "../../module-1/network"

  mock_outputs = {
    network_id = "projects/mock/global/networks/mock"
    subnet_id  = "projects/mock/regions/europe-west2/subnetworks/mock"
  }
  mock_outputs_allowed_terraform_commands = ["validate", "plan"]
}

dependencies {
  # NAT: private nodes pull images from outside Google (e.g. ghcr.io for ESO)
  paths = ["../apis", "../../module-1/cloud-nat"]
}

inputs = {
  name       = "learning-gke"
  network_id = dependency.network.outputs.network_id
  subnet_id  = dependency.network.outputs.subnet_id

  # Secondary ranges of the subnet, declared in module-1/network
  pods_range_name     = "gke-pods"
  services_range_name = "gke-services"

  # Created in module-0/1-bootstrap with minimal roles
  node_service_account = "gke-nodes@${include.root.locals.project}.iam.gserviceaccount.com"

  # Practice cluster is torn down the same day. Production keeps the module default (true).
  deletion_protection = false

  labels = {
    course = "databases"
    module = "module-4"
  }
}
