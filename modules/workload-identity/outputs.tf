output "members" {
  description = "IAM members of the Kubernetes SAs"
  value       = values(local.members)
}
