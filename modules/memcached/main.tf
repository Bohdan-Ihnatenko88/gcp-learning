# Memorystore for Memcached through Private Service Access. A pure cache: a
# node failure loses the keys on that node, there is no persistence or AUTH.

resource "google_memcache_instance" "this" {
  project          = var.project_id
  name             = var.name
  region           = var.region
  memcache_version = var.memcache_version
  labels           = var.labels

  authorized_network   = var.network_id
  reserved_ip_range_id = [var.allocated_ip_range]

  # Nodes are spread across zones of the region
  node_count = var.node_count

  node_config {
    cpu_count      = var.node_cpu_count
    memory_size_mb = var.node_memory_mb
  }

  # Only when there are params: an empty block is not returned by the API, so
  # terraform would see it as missing and replace the instance on every apply
  dynamic "memcache_parameters" {
    for_each = length(var.params) > 0 ? [1] : []
    content {
      params = var.params
    }
  }

  maintenance_policy {
    weekly_maintenance_window {
      day      = "SUNDAY"
      duration = "10800s"
      start_time {
        hours   = 3 # UTC
        minutes = 0 # the API returns zeros, so they are set to avoid a diff
        seconds = 0
        nanos   = 0
      }
    }
  }

  deletion_protection = var.deletion_protection
}
