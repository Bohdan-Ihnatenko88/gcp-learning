output "discovery_endpoint" {
  description = "host:port that returns the node list (auto-discovery clients)"
  value       = google_memcache_instance.this.discovery_endpoint
}

output "nodes" {
  value = [for n in google_memcache_instance.this.memcache_nodes : "${n.host}:${n.port}"]
}
