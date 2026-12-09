variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "name" {
  type = string
}

variable "network_id" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "pods_range_name" {
  description = "Secondary range of the subnet for pod IPs"
  type        = string
}

variable "services_range_name" {
  description = "Secondary range of the subnet for service IPs"
  type        = string
}

variable "node_service_account" {
  description = "SA of the nodes, with roles/container.defaultNodeServiceAccount only"
  type        = string
}

variable "release_channel" {
  description = "RAPID, REGULAR or STABLE"
  type        = string
  default     = "REGULAR"
}

variable "deletion_protection" {
  type    = bool
  default = true
}

variable "labels" {
  type    = map(string)
  default = {}
}
