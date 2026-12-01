output "host" {
  value = google_redis_instance.this.host
}

output "port" {
  value = google_redis_instance.this.port
}

output "read_endpoint" {
  description = "Read replicas endpoint, empty without replicas"
  value       = google_redis_instance.this.read_endpoint
}

output "auth_secret" {
  value = google_secret_manager_secret.auth.id
}

output "server_ca_cert" {
  description = "CA to verify the server with TLS (redis-cli --cacert)"
  value       = google_redis_instance.this.server_ca_certs[0].cert
}
