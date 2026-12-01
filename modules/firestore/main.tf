# Firestore database in Native mode with composite indexes. Reached through
# Google APIs; access is IAM (server side) or security rules (clients).

resource "google_firestore_database" "this" {
  project     = var.project_id
  name        = var.name
  location_id = var.location_id

  # Native vs Datastore mode is chosen once and cannot be changed
  type             = "FIRESTORE_NATIVE"
  concurrency_mode = "OPTIMISTIC"

  point_in_time_recovery_enablement = "POINT_IN_TIME_RECOVERY_ENABLED" # 7-day PITR
  delete_protection_state           = var.deletion_protection ? "DELETE_PROTECTION_ENABLED" : "DELETE_PROTECTION_DISABLED"

  # DELETE: terraform destroy deletes the database (blocked while protection is on)
  deletion_policy = "DELETE"
}

# Queries with filters or ordering on several fields need a composite index
resource "google_firestore_index" "this" {
  for_each = var.composite_indexes

  project    = var.project_id
  database   = google_firestore_database.this.name
  collection = each.value.collection

  dynamic "fields" {
    for_each = each.value.fields
    content {
      field_path = fields.value.field_path
      order      = fields.value.order
    }
  }
}
