variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "name" {
  type = string
}

variable "tier" {
  description = "STANDARD_HA = replica in another zone with automatic failover; BASIC = single node, no SLA"
  type        = string
  default     = "STANDARD_HA"

  validation {
    condition     = contains(["BASIC", "STANDARD_HA"], var.tier)
    error_message = "tier must be BASIC or STANDARD_HA."
  }
}

variable "redis_version" {
  type    = string
  default = "REDIS_7_2"
}

variable "memory_size_gb" {
  type    = number
  default = 5
}

variable "replica_count" {
  description = "Read replicas (STANDARD_HA only), 0 = failover replica only"
  type        = number
  default     = 1
}

variable "network_id" {
  type = string
}

variable "allocated_ip_range" {
  description = "Name of the PSA range"
  type        = string
}

variable "redis_configs" {
  type = map(string)
  default = {
    "maxmemory-policy" = "allkeys-lru"
  }
}

variable "rdb_snapshot_period" {
  description = "RDB persistence: ONE_HOUR, SIX_HOURS, TWELVE_HOURS, TWENTY_FOUR_HOURS; null = no persistence"
  type        = string
  default     = "TWELVE_HOURS"
}

variable "secret_accessors" {
  description = "Who can read the AUTH string: serviceAccount:... / group:..."
  type        = list(string)
  default     = []
}

variable "auth_secret_version" {
  description = "Bump after rotating the AUTH string to write it to Secret Manager again"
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
