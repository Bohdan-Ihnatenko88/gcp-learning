output "instance" {
  value = google_spanner_instance.this.name
}

output "database" {
  value = google_spanner_database.this.name
}
