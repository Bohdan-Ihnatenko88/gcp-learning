include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${get_repo_root()}/modules/apis"
}

# APIs are free, so they are enabled even while the database is not deployed
inputs = {
  apis = ["alloydb.googleapis.com"]
}
