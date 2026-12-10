# AlloyDB. Fields and defaults: modules/db-monitoring/locals.tf

locals {
  definitions = [
    {
      name               = "AlloyDB CPU above 80%"
      priority           = "WARNING"
      resource_type      = "alloydb.googleapis.com/Instance"
      metric_type        = "alloydb.googleapis.com/instance/cpu/average_utilization"
      per_series_aligner = "ALIGN_MEAN"
      threshold          = 0.8
      duration           = "600s"
      summary            = "Check Query Insights of the instance. For a read pool: add nodes. For the primary: move reads to the read pool."
    },
  ]
}
