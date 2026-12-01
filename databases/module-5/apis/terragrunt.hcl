include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${get_repo_root()}/modules/apis"
}

inputs = {
  apis = [
    "redis.googleapis.com",
    "memcache.googleapis.com",
  ]
}
