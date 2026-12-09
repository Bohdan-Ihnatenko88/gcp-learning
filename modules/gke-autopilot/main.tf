# GKE Autopilot: Google manages nodes, scaling and security defaults.
# Workload Identity is always on in Autopilot: pods get GCP permissions through
# their Kubernetes service account, no JSON keys.

resource "google_container_cluster" "this" {
  project  = var.project_id
  name     = var.name
  location = var.region # regional: control plane and nodes in several zones

  enable_autopilot = true

  network    = var.network_id
  subnetwork = var.subnet_id

  # VPC-native: pod and service IPs come from the subnet's secondary ranges, so
  # pods reach Cloud SQL / Memorystore over PSA directly
  ip_allocation_policy {
    cluster_secondary_range_name  = var.pods_range_name
    services_secondary_range_name = var.services_range_name
  }

  # Nodes without external IPs; outbound traffic goes through Cloud NAT
  private_cluster_config {
    enable_private_nodes = true
  }

  # Control plane only through the DNS endpoint: every request is checked by
  # IAM, no IP allowlists. IP endpoints (public and private) are off.
  control_plane_endpoints_config {
    dns_endpoint_config {
      allow_external_traffic = true
    }
    ip_endpoints_config {
      enabled = false
    }
  }

  # Dedicated node SA with minimal roles instead of the Compute default SA (Editor)
  cluster_autoscaling {
    auto_provisioning_defaults {
      service_account = var.node_service_account
      oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]
    }
  }

  release_channel {
    channel = var.release_channel
  }

  # Upgrades only at the weekend night, UTC
  maintenance_policy {
    recurring_window {
      start_time = "2025-01-04T01:00:00Z"
      end_time   = "2025-01-04T07:00:00Z"
      recurrence = "FREQ=WEEKLY;BYDAY=SA,SU"
    }
  }

  resource_labels = var.labels

  deletion_protection = var.deletion_protection
}
