output "name" {
  value = google_container_cluster.this.name
}

output "location" {
  value = google_container_cluster.this.location
}

output "dns_endpoint" {
  description = "kubectl goes here: gcloud container clusters get-credentials --dns-endpoint"
  value       = google_container_cluster.this.control_plane_endpoints_config[0].dns_endpoint_config[0].endpoint
}

output "workload_pool" {
  description = "Workload Identity pool: PROJECT.svc.id.goog"
  value       = "${var.project_id}.svc.id.goog"
}
