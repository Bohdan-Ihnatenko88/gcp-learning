locals {
  # User-friendly operators -> Cloud Monitoring comparisons
  operator_map = {
    ">"  = "COMPARISON_GT"
    ">=" = "COMPARISON_GE"
    "<"  = "COMPARISON_LT"
    "<=" = "COMPARISON_LE"
  }

  # Fields of an alert definition (alerts/<pack>.hcl) and their defaults
  defaults = {
    is_paused            = false
    priority             = "WARNING" # CRITICAL, ERROR, WARNING
    summary              = "No summary provided"
    resource_type        = null
    metric_type          = null
    filter               = null # extra filter, ANDed: resource.labels.database_id = "..."
    per_series_aligner   = "ALIGN_MEAN"
    alignment_period     = "60s"
    cross_series_reducer = null
    group_bys            = []
    operator             = ">"
    threshold            = 0
    duration             = "0s" # how long the condition must hold
    auto_close           = "1800s"
  }

  # pack/name => rule: defaults <- definition <- override by name
  rules = merge([
    for pack, definitions in var.alert_groups : {
      for d in definitions : "${pack}/${d.name}" => merge(
        local.defaults,
        d,
        try(var.alert_overrides[d.name], {}),
        { pack = pack },
      )
    }
  ]...)
}
