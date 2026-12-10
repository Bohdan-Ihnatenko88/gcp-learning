# Memorystore for Redis. Fields and defaults: modules/db-monitoring/locals.tf

locals {
  definitions = [
    {
      name               = "Redis memory above 80%"
      priority           = "WARNING"
      resource_type      = "redis_instance"
      metric_type        = "redis.googleapis.com/stats/memory/usage_ratio"
      per_series_aligner = "ALIGN_MEAN"
      threshold          = 0.8
      duration           = "300s"
      summary            = "Near maxmemory Redis evicts keys (maxmemory-policy). Check keys without TTL (redis-cli --bigkeys) or scale memory_size_gb."
    },
  ]
}
