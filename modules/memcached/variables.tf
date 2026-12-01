variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "name" {
  type = string
}

variable "memcache_version" {
  type    = string
  default = "MEMCACHE_1_6_15"
}

variable "node_count" {
  description = "More nodes = less of the cache lost when one fails"
  type        = number
  default     = 3
}

variable "node_cpu_count" {
  type    = number
  default = 1
}

variable "node_memory_mb" {
  type    = number
  default = 4096
}

variable "params" {
  type    = map(string)
  default = {}
}

variable "network_id" {
  type = string
}

variable "allocated_ip_range" {
  description = "Name of the PSA range"
  type        = string
}

variable "deletion_protection" {
  type    = bool
  default = true
}

variable "labels" {
  type    = map(string)
  default = {}
}
