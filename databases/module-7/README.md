# Module 7. Operations and monitoring

Most database problems are visible in advance in about ten metrics. Here they are
collected in three layers, each with its own job:

| Layer | Where | What it gives |
|---|---|---|
| Cloud Monitoring metrics of the services | [`monitoring`](monitoring) → [`modules/db-monitoring`](../../modules/db-monitoring) | Alerts and the "Postgres health" dashboard. Cloud SQL, Redis, AlloyDB and GKE publish them by themselves, nothing to install |
| postgres_exporter | [`k8s/module-7/pg-exporter.yaml`](../../k8s/module-7/pg-exporter.yaml) | What Cloud SQL does not show: dead tuples per table, locks, XID age per database. Google Managed Prometheus scrapes it |
| Grafana | [`k8s/module-7/grafana-values.yaml`](../../k8s/module-7/grafana-values.yaml) | One place for both: Cloud Monitoring data source, PromQL for the `pg_*` series |

```mermaid
flowchart LR
    sql[("Cloud SQL")] -->|built-in metrics| cm["Cloud Monitoring"]
    redis[("Redis")] -->|built-in metrics| cm
    exp["postgres_exporter<br/>+ Auth Proxy"] -->|"SQL as pg-exporter (pg_monitor)"| sql
    gmp["Managed Prometheus"] -->|scrapes :9187| exp
    gmp -->|"pg_* series"| cm
    cm --> alerts["Alert policies"] --> mail["db-alerts channel"]
    cm --> dash["Dashboard Postgres health"]
    cm --> graf["Grafana<br/>(Workload Identity)"]
```

## Alerts and dashboards as data

As in the production catalog, the module knows nothing about specific alerts:

| What | Where | Change it by |
|---|---|---|
| Alert packs | [`alerts/infra/*.hcl`](../../alerts/infra): `locals { definitions = [...] }` | Adding a definition to a pack |
| Which packs are on, per-alert tuning | [`monitoring/terragrunt.hcl`](monitoring/terragrunt.hcl): `enabled_alerts`, `alert_overrides` | `"Cloud SQL CPU above 80%" = { threshold = 0.9 }` |
| Connections per instance | Same unit: `cloudsql_max_connections` | One line per instance |
| Dashboards | [`dashboards/*.json`](../../dashboards), listed in `dashboards` of the unit | Export from the console (Dashboards → ⋮ → JSON) into the file |
| Fields and defaults of a definition | [`modules/db-monitoring/locals.tf`](../../modules/db-monitoring/locals.tf) | - |

A definition:
```hcl
{
  name               = "Cloud SQL CPU above 80%"
  priority           = "WARNING"                    # CRITICAL, ERROR, WARNING
  resource_type      = "cloudsql_database"
  metric_type        = "cloudsql.googleapis.com/database/cpu/utilization"
  per_series_aligner = "ALIGN_MEAN"
  threshold          = 0.8
  duration           = "600s"                       # how long it must hold
  summary            = "Runbook: what to check first"
}
```

## Alerts

| Policy | Condition | Severity |
|---|---|---|
| Cloud SQL instance is down | `database/up` < 1 for 5 min | CRITICAL |
| Connections above 80% of max_connections | `num_backends` > 20 of 25 for 5 min (db-f1-micro) | ERROR |
| Transaction ID utilization above 50% | Wraparound risk | ERROR |
| Replica lag above 60s | Only when replicas exist | ERROR |
| CPU above 80% / memory above 90% | For 10 min | WARNING |
| Disk above 85% | At once | WARNING |
| Deadlocks | Any in 5 min | WARNING |
| Redis memory above 80% | For 5 min | WARNING |
| AlloyDB CPU above 80% | For 10 min | WARNING |
| GKE container restarting | More than 3 restarts in 10 min | WARNING |

Each policy carries a short runbook (what to check first); it is in the alert email and in
the incident in the console. Policies cover the whole project: a new instance gets them
without a change.

## Cost

Built-in metrics, alert policies and dashboards are free. Managed Prometheus bills ingested
samples: postgres_exporter every 30 s is a few cents a day. Grafana and the exporter pods in
Autopilot: about $0.5/day.

## 1. Bootstrap

Admin, locally. Adds the `monitoring.editor` role to `terraform-apply`, the `pg-exporter`
and `grafana` SAs and the alert channel. In `1-bootstrap/terraform.tfvars`:

```hcl
alert_email = "you@gmail.com"
```
```bash
cd databases/module-0/1-bootstrap && terraform apply
```

Google sends a confirmation email to the channel address only for some channel types;
email channels work at once.

Then merge the PR. Apply creates the alert policies, the dashboard, the `pg-exporter` IAM
user in Cloud SQL and the Workload Identity bindings.

## 2. Role for the exporter

As in module 4: a temporary grant for the postgres password, then on the bastion:

```bash
gcloud compute scp databases/module-7/sql/*.sql db-bastion:~ --zone europe-west2-a --tunnel-through-iap
gcloud compute ssh db-bastion --zone europe-west2-a --tunnel-through-iap
```
```bash
export PGPASSWORD=$(gcloud secrets versions access latest --secret learning-pg-postgres-password)
IP=$(gcloud sql instances describe learning-pg --format='value(ipAddresses[0].ipAddress)')
psql "host=$IP sslmode=require dbname=app user=postgres" -f V1__pg_exporter.sql
unset PGPASSWORD
```

## 3. postgres_exporter

```bash
kubectl apply -f k8s/module-7/pg-exporter.yaml
kubectl -n monitoring rollout status deploy/pg-exporter
kubectl -n monitoring port-forward deploy/pg-exporter 9187 &
curl -s localhost:9187/metrics | grep -E '^pg_up|^pg_stat_user_tables_n_dead_tup|^pg_database_wraparound'
kill %1
```

`pg_up 1` means the exporter signed in through the proxy. After a couple of minutes the
series are in Cloud Monitoring: **Metrics Explorer → PromQL**:

```promql
pg_stat_user_tables_n_dead_tup{namespace="monitoring"}
```

## 4. Grafana

```bash
helm repo add grafana-community https://grafana-community.github.io/helm-charts
helm repo update
helm install grafana grafana-community/grafana -n monitoring --version 14.5.0 \
  -f k8s/module-7/grafana-values.yaml --wait
```
```bash
kubectl -n monitoring get secret grafana -o jsonpath='{.data.admin-password}' | base64 -d; echo
kubectl -n monitoring port-forward svc/grafana 3000:80
```

Open http://localhost:3000, user `admin`. The **Cloud Monitoring** data source is already
there and signs in through Workload Identity (Connections → Data sources → Save & test).

Course exercise: build a "Postgres health" dashboard in Grafana with connections, replica
lag, dead tuples and XID age. Queries to start with:

| Panel | Data source query |
|---|---|
| Connections by state | Metrics: `cloudsql.googleapis.com/database/postgresql/num_backends_by_state`, group by `metric.label.state` |
| Dead tuples per table | PromQL: `topk(10, pg_stat_user_tables_n_dead_tup)` |
| XID age per database | PromQL: `pg_database_wraparound_age_datfrozenxid_seconds` |
| Long transactions | PromQL: `pg_long_running_transactions_oldest_timestamp_seconds` |

Exact `pg_*` names are in the exporter output from step 3.

## 5. Check the alerts

1. **Monitoring → Alerting**: the policies are there, none open.
2. **Monitoring → Dashboards → Postgres health**: charts have data, one line per instance.
3. Fire the connections alert: open more than 20 connections and hold them for 5 min.
   On the bastion (as `db-bastion`, read only, safe):
   ```bash
   for i in $(seq 1 21); do
     psql "host=127.0.0.1 dbname=app user=db-bastion@gcp-learning-bohdan88.iam" -c 'SELECT pg_sleep(600)' &
   done
   ```
   Within ~6 minutes an incident opens and an email arrives with the runbook. `kill %%` or
   wait 10 minutes: the incident closes on its own.

   db-f1-micro has 25 connections in total, 3 of them reserved: with 21 sessions held the
   application gets errors, which is exactly what the alert warns about.

`scripts/verify.sh` checks the policies, the dashboard and the channel.

## 6. Turn off

```bash
helm uninstall grafana -n monitoring
kubectl delete namespace monitoring
```

The `wi-*` stacks go together with `module-4/gke` (set `deploy = false` in all of them).
Alerts and the dashboard stay: they cost nothing.
