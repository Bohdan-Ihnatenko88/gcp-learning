include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  # AlloyDB costs about $10+ a day even at the minimum size. Set to true in a PR
  # for a practice session; see README "Turning a database on and off".
  deploy = true
}

# Leaves this stack out of `terragrunt run --all` (CI plan and apply) while deploy = false
exclude {
  if      = !local.deploy
  actions = ["all"]
}

terraform {
  source = "${get_repo_root()}/modules/alloydb"
}

dependency "network" {
  config_path = "../../module-1/network"

  mock_outputs = {
    network_id = "projects/mock/global/networks/mock"
  }
  mock_outputs_allowed_terraform_commands = ["validate", "plan"]
}

dependency "psa" {
  config_path = "../../module-1/private-service-access"

  mock_outputs = {
    range_name = "google-managed-services"
  }
  mock_outputs_allowed_terraform_commands = ["validate", "plan"]
}

dependencies {
  paths = ["../apis"]
}

inputs = {
  name               = "learning-alloydb"
  network_id         = dependency.network.outputs.network_id
  allocated_ip_range = dependency.psa.outputs.range_name

  # Cost trade-off: module defaults are the production values (REGIONAL,
  # 4 vCPU primary, read pool of 2 x 4 vCPU). Minimum here, read pool of 1 node
  # as the course asks.
  availability_type    = "ZONAL"
  primary_cpu_count    = 2
  read_pool_node_count = 1
  read_pool_cpu_count  = 2

  # Practice cluster is torn down the same day. Production keeps the module default (true).
  deletion_protection = false

  iam_users = ["serviceAccount:db-bastion@${include.root.locals.project}.iam.gserviceaccount.com"]

  labels = {
    course = "databases"
    module = "module-3"
  }
}
