include "root" {
  path   = find_in_parent_folders("root.hcl")
  expose = true
}

locals {
  # The free trial instance costs nothing for 90 days, but check that it is
  # offered in this region first (Console -> Spanner -> Create, or
  # gcloud spanner instance-configs list). Then set to true in a PR.
  deploy = true
}

exclude {
  if      = !local.deploy
  actions = ["all"]
}

terraform {
  source = "${get_repo_root()}/modules/spanner"
}

dependencies {
  paths = ["../apis"]
}

inputs = {
  name            = "learning-spanner"
  instance_config = "regional-${include.root.locals.region}"

  # Module default is PROVISIONED with autoscaling 1000-3000 PU (production)
  instance_type = "FREE_INSTANCE"

  database_name            = "bets"
  version_retention_period = "1h"

  # Course exercise: a bets table without a hotspot. UUID keys spread writes
  # across splits; a growing integer ID would send every insert to one split.
  # Bets are interleaved in users, so a user's bets are stored next to the user.
  ddl = [
    <<-EOT
    CREATE TABLE users (
      user_id STRING(36) NOT NULL,
      created_at TIMESTAMP NOT NULL OPTIONS (allow_commit_timestamp = true),
    ) PRIMARY KEY (user_id)
    EOT
    ,
    <<-EOT
    CREATE TABLE bets (
      user_id STRING(36) NOT NULL,
      bet_id STRING(36) NOT NULL,
      amount NUMERIC NOT NULL,
      created_at TIMESTAMP NOT NULL OPTIONS (allow_commit_timestamp = true),
    ) PRIMARY KEY (user_id, bet_id),
      INTERLEAVE IN PARENT users ON DELETE CASCADE
    EOT
  ]

  database_users = ["serviceAccount:db-bastion@${include.root.locals.project}.iam.gserviceaccount.com"]

  # Practice instance is torn down with the trial. Production keeps the module default (true).
  deletion_protection = false

  labels = {
    course = "databases"
    module = "module-6"
  }
}
