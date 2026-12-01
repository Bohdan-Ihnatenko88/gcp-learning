variable "project_id" {
  type = string
}

variable "name" {
  description = "(default) gets the free tier; named databases are billed from the first read"
  type        = string
  default     = "(default)"
}

variable "location_id" {
  description = "Region (europe-west2) or multi-region (eur3). Cannot be changed"
  type        = string
}

variable "composite_indexes" {
  description = "name => { collection, fields = [{ field_path, order = ASCENDING|DESCENDING }] }"
  type = map(object({
    collection = string
    fields = list(object({
      field_path = string
      order      = string
    }))
  }))
  default = {}
}

variable "deletion_protection" {
  type    = bool
  default = true
}
