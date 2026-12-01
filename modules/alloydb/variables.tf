variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "name" {
  description = "Cluster ID, also the prefix of instance and secret names"
  type        = string
}

variable "database_version" {
  type    = string
  default = "POSTGRES_16"
}

variable "network_id" {
  description = "VPC with a Private Service Access connection"
  type        = string
}

variable "allocated_ip_range" {
  description = "Name of the PSA range to take IPs from"
  type        = string
}

variable "availability_type" {
  description = "Primary: REGIONAL = standby in another zone with automatic failover; ZONAL = single zone"
  type        = string
  default     = "REGIONAL"

  validation {
    condition     = contains(["REGIONAL", "ZONAL"], var.availability_type)
    error_message = "availability_type must be REGIONAL or ZONAL."
  }
}

variable "primary_cpu_count" {
  description = "vCPUs of the primary; memory is 8 GB per vCPU. Minimum 2"
  type        = number
  default     = 4
}

variable "read_pool_node_count" {
  description = "Read pool nodes, 0 = no read pool"
  type        = number
  default     = 2
}

variable "read_pool_cpu_count" {
  type    = number
  default = 4
}

variable "database_flags" {
  description = "Extra flags, merged over the module defaults"
  type        = map(string)
  default     = {}
}

variable "iam_users" {
  description = "IAM principals that get a database user: user:... / serviceAccount:..."
  type        = list(string)
  default     = []
}

variable "backup_retention_count" {
  type    = number
  default = 14
}

variable "pitr_window_days" {
  type    = number
  default = 14
}

variable "admin_password_version" {
  description = "Bump to generate and set a new postgres password"
  type        = number
  default     = 1
}

variable "deletion_protection" {
  type    = bool
  default = true
}

variable "labels" {
  type    = map(string)
  default = {}
}
