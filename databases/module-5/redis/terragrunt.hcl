include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  # Paid while it exists. Set to true in a PR for a practice session;
  # see README "Turning a database on and off".
  deploy = true
}

# Leaves this stack out of `terragrunt run --all` (CI plan and apply) while deploy = false
exclude {
  if      = !local.deploy
  actions = ["all"]
}

terraform {
  source = "${get_repo_root()}/modules/redis"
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
  network_id         = dependency.network.outputs.network_id
  allocated_ip_range = dependency.psa.outputs.range_name

  # Practice instance is torn down the same day. Production keeps the module default (true).
  deletion_protection = false

  labels = {
    course = "databases"
    module = "module-5"
  }

  name = "learning-redis"

  # Course starts with BASIC (~$1.5/day), then switches to STANDARD_HA to try a
  # failover. Module defaults are the production values (STANDARD_HA, 5 GB, replica).
  tier           = "BASIC"
  memory_size_gb = 1
  replica_count  = 0

  # Who reads the AUTH string: the bastion for redis-cli, the application in GKE
  # through External Secrets (module-4)
  secret_accessors = [
    "serviceAccount:db-bastion@${include.root.locals.project}.iam.gserviceaccount.com",
    "serviceAccount:learning-app@${include.root.locals.project}.iam.gserviceaccount.com",
  ]
}
