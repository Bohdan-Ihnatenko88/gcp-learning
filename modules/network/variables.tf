variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "network_name" {
  type = string
}

variable "subnet_name" {
  type = string
}

variable "subnet_cidr" {
  type = string
}

variable "secondary_ranges" {
  description = "Secondary ranges of the subnet: name => CIDR (GKE pods and services)"
  type        = map(string)
  default     = {}
}
