include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "${get_repo_root()}/modules/network"
}

# Ordering only: APIs are enabled first
dependencies {
  paths = ["../apis"]
}

inputs = {
  network_name = "learning-vpc"
  subnet_name  = "learning-europe-west2"
  subnet_cidr  = "10.10.0.0/24"

  # GKE (module-4). Must not overlap the subnet or the PSA range 10.20.0.0/20.
  secondary_ranges = {
    gke-pods     = "10.100.0.0/16"
    gke-services = "10.101.0.0/20"
  }
}
