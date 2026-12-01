include "root" {
  path = find_in_parent_folders("root.hcl")
}

# No deploy switch: the (default) database is free within the daily free tier
# and costs nothing while idle.

terraform {
  source = "${get_repo_root()}/modules/firestore"
}

dependencies {
  paths = ["../apis"]
}

inputs = {
  location_id = "europe-west2"

  # Course exercise: "bets of a user, newest first" filters on user_id and orders
  # by created_at, which needs this index
  composite_indexes = {
    bets_by_user = {
      collection = "bets"
      fields = [
        { field_path = "user_id", order = "ASCENDING" },
        { field_path = "created_at", order = "DESCENDING" },
      ]
    }
  }
}
