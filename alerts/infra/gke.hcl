# GKE workloads. Fields and defaults: modules/db-monitoring/locals.tf

locals {
  definitions = [
    {
      name                 = "GKE container restarting"
      priority             = "WARNING"
      resource_type        = "k8s_container"
      metric_type          = "kubernetes.io/container/restart_count"
      per_series_aligner   = "ALIGN_DELTA"
      alignment_period     = "600s"
      cross_series_reducer = "REDUCE_SUM"
      group_bys            = ["resource.label.namespace_name", "resource.label.pod_name", "resource.label.container_name"]
      threshold            = 3
      summary              = "kubectl -n <namespace> describe pod <pod> and kubectl logs --previous: OOMKilled, a failing probe, or the Auth Proxy cannot reach the database."
    },
  ]
}
