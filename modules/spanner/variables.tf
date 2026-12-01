variable "project_id" {
  type = string
}

variable "name" {
  type = string
}

variable "instance_config" {
  description = "regional-<region> or a multi-region config such as eur3"
  type        = string
}

variable "instance_type" {
  description = "PROVISIONED or FREE_INSTANCE"
  type        = string
  default     = "PROVISIONED"

  validation {
    condition     = contains(["PROVISIONED", "FREE_INSTANCE"], var.instance_type)
    error_message = "instance_type must be PROVISIONED or FREE_INSTANCE."
  }
}

variable "edition" {
  description = "STANDARD, ENTERPRISE or ENTERPRISE_PLUS. Autoscaling needs ENTERPRISE or higher"
  type        = string
  default     = "ENTERPRISE"
}

variable "min_processing_units" {
  type    = number
  default = 1000
}

variable "max_processing_units" {
  type    = number
  default = 3000
}

variable "database_name" {
  type = string
}

variable "ddl" {
  type    = list(string)
  default = []
}

variable "version_retention_period" {
  description = "PITR window, 1h to 7d"
  type        = string
  default     = "7d"
}

variable "database_users" {
  description = "Who can read and write the database: serviceAccount:... / group:..."
  type        = list(string)
  default     = []
}

variable "deletion_protection" {
  type    = bool
  default = true
}

variable "labels" {
  type    = map(string)
  default = {}
}
