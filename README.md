# gcp-learning

Hands-on project for the "Databases in GCP" course: a GCP project built the way production
infrastructure is built. Terraform/Terragrunt, every change through a pull request, applied by
GitHub Actions after manual approval, no service account keys.

Setup from scratch: [docs/SETUP.md](docs/SETUP.md).

## What creates what

| Folder | Resources | Applied by |
|---|---|---|
| [`databases/module-0/0-seed`](databases/module-0/0-seed) | Project, billing link, budget alert | Admin, locally |
| [`databases/module-0/1-bootstrap`](databases/module-0/1-bootstrap) | APIs, state bucket, `terraform-plan` / `terraform-apply` SAs, Workload Identity Federation, workload SAs (`db-bastion`, `learning-app`, `gke-nodes`, `pg-exporter`, `grafana`), all project roles, PAM entitlement, alert channel | Admin, locally |
| [`databases/module-1/apis`](databases/module-1/apis) | Compute, Service Networking and IAP APIs | CI |
| [`databases/module-1/network`](databases/module-1/network) | VPC `learning-vpc`, subnet `10.10.0.0/24` with GKE ranges `10.100.0.0/16` (pods), `10.101.0.0/20` (services) | CI |
| [`databases/module-1/cloud-nat`](databases/module-1/cloud-nat) | Cloud Router + NAT: outbound internet for VMs without an external IP | CI |
| [`databases/module-1/private-service-access`](databases/module-1/private-service-access) | Reserved range `10.20.0.0/20` + peering with Google services | CI |
| [`databases/module-2/apis`](databases/module-2/apis) | Cloud SQL Admin and Secret Manager APIs | CI |
| [`databases/module-2/cloud-sql-postgres`](databases/module-2/cloud-sql-postgres) | Cloud SQL PostgreSQL 17, private IP only, database `app`, postgres password in Secret Manager | CI |
| [`databases/module-2/bastion`](databases/module-2/bastion) | VM `db-bastion` without an external IP, SSH through IAP, Cloud SQL Auth Proxy on `localhost:5432` | CI |
| [`databases/module-3/alloydb`](databases/module-3/alloydb) | AlloyDB cluster, primary + read pool of 1 node, IAM login. **Off by default** | CI |
| [`databases/module-4`](databases/module-4) | GKE Autopilot, Workload Identity for the app, Postgres roles, JIT access. **Off by default**. Runbook in its README | CI + admin |
| [`databases/module-7`](databases/module-7) | Alert policies and the "Postgres health" dashboard on Cloud Monitoring, postgres_exporter and Grafana in GKE. Runbook in its README | CI + admin |
| [`databases/module-5/redis`](databases/module-5/redis) | Memorystore Redis with AUTH and TLS, AUTH string in Secret Manager. **Off by default** | CI |
| [`databases/module-5/memcached`](databases/module-5/memcached) | Memorystore Memcached, 1 node. **Off by default** | CI |
| [`databases/module-6/spanner`](databases/module-6/spanner) | Spanner free trial instance, database `bets` with the course schema. **Off by default** | CI |
| [`databases/module-6/firestore`](databases/module-6/firestore) | Firestore `(default)` in Native mode, PITR, composite index for `bets` | CI |
| `databases/module-{3,4,5,6}/apis` | APIs for the databases above (free, always on) | CI |
| [`modules/`](modules) | Terraform code the stacks above call | - |
| [`alerts/`](alerts), [`dashboards/`](dashboards) | Alert packs and dashboard JSON, data for `databases/module-7/monitoring` | - |
| [`root.hcl`](root.hcl) | Shared provider and GCS state backend for all stacks | - |
| [`.github/workflows/`](.github/workflows) | `lint` and `plan` on PRs, `apply` after merge | - |

## Dependencies

Each stack reads the outputs of the one it depends on, so they are created top to bottom
and destroyed bottom to top.

```mermaid
flowchart TD
    seed["0-seed<br/>project, billing, budget"]
    boot["1-bootstrap<br/>state bucket, SAs, WIF"]
    apis["apis<br/>compute, servicenetworking, iap"]
    vpc["network<br/>VPC + subnet 10.10.0.0/24"]
    psa["private-service-access<br/>range 10.20.0.0/20 + peering"]
    apis2["module-2 apis<br/>sqladmin, secretmanager"]
    sql[("cloud-sql-postgres<br/>private IP from 10.20.0.0/20")]
    nat["cloud-nat<br/>router + NAT"]
    bastion["bastion<br/>VM, IAP SSH, Auth Proxy"]
    alloy[("alloydb<br/>module-3")]
    redis[("redis + memcached<br/>module-5")]
    spanner[("spanner + firestore<br/>module-6")]

    seed --> boot
    boot -->|"CI can sign in"| apis
    apis --> vpc
    vpc -->|network_id| psa
    vpc -->|network_id| sql
    psa -->|range_name| sql
    apis2 --> sql
    vpc --> nat
    sql -->|connection_name| bastion
    nat -->|apt| bastion
    boot -->|db-bastion SA| bastion
    psa -->|range_name| alloy
    psa -->|range_name| redis
    vpc -.->|"Google APIs, no PSA"| spanner

    classDef admin fill:#fde2e2,stroke:#c0392b
    classDef ci fill:#e3f1fd,stroke:#2471a3
    classDef planned stroke-dasharray: 5 5
    class seed,boot admin
    class apis,vpc,psa,apis2,sql,nat,bastion ci
    class alloy,redis planned
```

Red: applied by an admin locally. Blue: applied by CI. Dashed outline: paid databases that are
off by default. Spanner and Firestore are not in the VPC: they are reached through Google APIs
(Private Google Access on the subnet).

## Turning a database on and off

Paid practice stacks (AlloyDB, GKE, Redis, Memcached, Spanner) have a switch at the top of their
`terragrunt.hcl`:

```hcl
locals {
  deploy = false
}
```

While it is `false`, an `exclude` block leaves the stack out of `terragrunt run --all`, so CI
neither plans nor applies it. To practice:

1. PR with `deploy = true`: the plan shows what will be created, apply creates it after approval.
2. When done, delete the resources as `terraform-apply`. CI never destroys: `deploy = false`
   only stops managing the stack.
   ```bash
   cd databases/module-3/alloydb
   GOOGLE_IMPERSONATE_SERVICE_ACCOUNT=terraform-apply@gcp-learning-bohdan88.iam.gserviceaccount.com terragrunt destroy
   ```
3. PR with `deploy = false`.

Practice stacks set `deletion_protection = false` so they can be torn down the same day; the
modules default to `true`, as in production.

Rough cost while on (europe-west2): AlloyDB ~$10/day, Redis BASIC 1 GB ~$1.5/day,
Memcached 1 node ~$1.5/day, Spanner free trial $0 for 90 days.

## Checking what was created

[`scripts/verify.sh`](scripts/verify.sh) (`mise run verify`) checks every resource with
`gcloud`, read-only: APIs, IAM, network, PSA, NAT, firewall, Cloud SQL settings, the bastion.
`--e2e` also signs in to the bastion through IAP and runs `psql`.

## Connecting to Cloud SQL

The database has only a private IP. Access goes through the bastion VM:

```bash
gcloud compute ssh db-bastion --zone europe-west2-a --tunnel-through-iap
psql "host=127.0.0.1 dbname=app user=db-bastion@gcp-learning-bohdan88.iam"
```

The Auth Proxy on the VM handles TLS and signs in as the VM's service account (IAM
authentication, no password). Project owners have access; others need to be in
`db_operators` in [1-bootstrap](databases/module-0/1-bootstrap). The `postgres` password is
for emergencies only and is in Secret Manager (`learning-pg-postgres-password`).

A new IAM user can connect but has no permissions on data. They come from the roles
migration in [module-4/sql](databases/module-4/sql): the bastion gets `app_ro` (read only),
the application `app_rw`. Runbook: [module-4 README](databases/module-4/README.md#3-database-roles).

### Other databases from the bastion

```bash
# AlloyDB: IAM login, the token is the password
PGPASSWORD=$(gcloud auth print-access-token) psql "host=<primary_ip> sslmode=require dbname=postgres user=db-bastion@gcp-learning-bohdan88.iam"

# Redis: AUTH string from Secret Manager, CA from the instance
gcloud redis instances describe learning-redis --region europe-west2 --format='value(serverCaCerts[0].cert)' > ca.pem
redis-cli -h <host> -p 6378 --tls --cacert ca.pem -a "$(gcloud secrets versions access latest --secret learning-redis-auth)"

# Memcached: plain text protocol
printf 'stats\r\nquit\r\n' | nc <node_ip> 11211

# Spanner and Firestore: through Google APIs
gcloud spanner databases execute-sql bets --instance learning-spanner --sql 'SELECT 1'
```

## How a change gets applied

```mermaid
flowchart LR
    pr["PR"] --> lint["lint<br/>fmt, tflint, trivy"]
    pr --> plan["plan<br/>as terraform-plan<br/>result in PR comment"]
    lint --> merge["merge to main"]
    plan --> merge
    merge --> approve["approval in<br/>Production environment"]
    approve --> apply["apply<br/>as terraform-apply"]
```
