output "cluster_name" {
  value = google_alloydb_cluster.this.name
}

output "primary_ip" {
  description = "Read/write endpoint"
  value       = google_alloydb_instance.primary.ip_address
}

output "read_pool_ip" {
  description = "Read-only endpoint, null without a read pool"
  value       = try(google_alloydb_instance.read_pool[0].ip_address, null)
}

output "admin_password_secret" {
  value = google_secret_manager_secret.admin_password.id
}
