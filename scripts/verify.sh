#!/usr/bin/env bash
# Read-only check that everything the stacks create exists and is configured
# as intended. Uses the active gcloud account; it needs read access to the project.
#
#   scripts/verify.sh          # resource checks
#   scripts/verify.sh --e2e    # + SSH to the bastion through IAP and run psql
#
# Exit code 0 = all checks passed.

set -uo pipefail

PROJECT="${PROJECT:-gcp-learning-bohdan88}"
REGION="${REGION:-europe-west2}"
ZONE="${ZONE:-${REGION}-a}"
NETWORK="learning-vpc"
SUBNET="learning-europe-west2"
SQL_INSTANCE="learning-pg"
BASTION="db-bastion"
BASTION_SA="db-bastion@${PROJECT}.iam.gserviceaccount.com"
DB_IAM_USER="db-bastion@${PROJECT}.iam"

E2E=false
[[ "${1:-}" == "--e2e" ]] && E2E=true

for bin in gcloud jq; do
  command -v "$bin" >/dev/null || { echo "$bin is required" >&2; exit 2; }
done

g() { gcloud --project "$PROJECT" --quiet "$@" 2>/dev/null; }

pass=0
fail=0
ok()      { printf '  \033[32m✔\033[0m %s\n' "$1"; pass=$((pass + 1)); }
bad()     { printf '  \033[31m✘\033[0m %s\n' "$1"; fail=$((fail + 1)); }
section() { printf '\n\033[1m%s\033[0m\n' "$1"; }
skip()    { printf '  \033[33m-\033[0m %s\n' "$1"; }

# check "<description>" <command...>: passes when the command succeeds
check() {
  local desc="$1"
  shift
  if "$@" >/dev/null 2>&1; then ok "$desc"; else bad "$desc"; fi
}

# expect "<description>" "<expected>" "<actual>"
expect() {
  if [[ "$3" == "$2" ]]; then ok "$1"; else bad "$1 (expected '$2', got '${3:-<empty>}')"; fi
}

echo "Project: $PROJECT, account: $(gcloud config get-value account 2>/dev/null)"

# --- APIs -----------------------------------------------------------------
section "APIs"
enabled=$(g services list --enabled --format='value(config.name)')
for api in compute servicenetworking iap sqladmin secretmanager iam iamcredentials sts storage; do
  if grep -qx "${api}.googleapis.com" <<<"$enabled"; then ok "$api"; else bad "$api not enabled"; fi
done

# --- Bootstrap: service accounts and roles ----------------------------------
section "Service accounts (1-bootstrap)"
for sa in terraform-plan terraform-apply db-bastion learning-app gke-nodes pg-exporter grafana; do
  check "$sa exists" g iam service-accounts describe "${sa}@${PROJECT}.iam.gserviceaccount.com"
done

policy=$(g projects get-iam-policy "$PROJECT" --format=json)
has_role() { jq -e --arg r "$1" --arg m "$2" '.bindings[] | select(.role == $r) | .members[] | select(. == $m)' <<<"$policy" >/dev/null; }

for role in roles/cloudsql.client roles/cloudsql.instanceUser roles/alloydb.client roles/alloydb.databaseUser \
  roles/datastore.user roles/logging.logWriter roles/monitoring.metricWriter; do
  if has_role "$role" "serviceAccount:$BASTION_SA"; then ok "db-bastion has $role"; else bad "db-bastion missing $role"; fi
done
for role in roles/cloudsql.client roles/cloudsql.instanceUser; do
  if has_role "$role" "serviceAccount:learning-app@${PROJECT}.iam.gserviceaccount.com"; then ok "learning-app has $role"; else bad "learning-app missing $role"; fi
done
if has_role roles/container.defaultNodeServiceAccount "serviceAccount:gke-nodes@${PROJECT}.iam.gserviceaccount.com"; then
  ok "gke-nodes has roles/container.defaultNodeServiceAccount"
else
  bad "gke-nodes missing roles/container.defaultNodeServiceAccount"
fi
for role in roles/compute.networkAdmin roles/compute.securityAdmin roles/cloudsql.admin roles/container.clusterAdmin roles/monitoring.editor; do
  if has_role "$role" "serviceAccount:terraform-apply@${PROJECT}.iam.gserviceaccount.com"; then
    ok "terraform-apply has $role"
  else
    bad "terraform-apply missing $role"
  fi
done
if has_role roles/resourcemanager.projectIamAdmin "serviceAccount:terraform-apply@${PROJECT}.iam.gserviceaccount.com"; then
  bad "terraform-apply has projectIamAdmin (it could grant itself any role)"
else
  ok "terraform-apply has no projectIamAdmin"
fi

check "WIF provider github exists" g iam workload-identity-pools providers describe github \
  --location global --workload-identity-pool github
check "state bucket ${PROJECT}-tfstate exists" g storage buckets describe "gs://${PROJECT}-tfstate"

# --- Network ----------------------------------------------------------------
section "Network (module-1)"
check "VPC $NETWORK exists" g compute networks describe "$NETWORK"

subnet=$(g compute networks subnets describe "$SUBNET" --region "$REGION" --format=json)
expect "subnet CIDR" "10.10.0.0/24" "$(jq -r '.ipCidrRange // empty' <<<"$subnet")"
expect "subnet Private Google Access" "true" "$(jq -r '.privateIpGoogleAccess // empty' <<<"$subnet")"

psa_range=$(g compute addresses describe google-managed-services --global --format=json)
expect "PSA range" "10.20.0.0/20" "$(jq -r '(.address // "") + "/" + ((.prefixLength // "") | tostring)' <<<"$psa_range")"
expect "PSA range purpose" "VPC_PEERING" "$(jq -r '.purpose // empty' <<<"$psa_range")"

peering_state=$(g compute networks peerings list --network "$NETWORK" --format=json |
  jq -r '.[].peerings[]? | select(.name == "servicenetworking-googleapis-com") | .state')
expect "PSA peering state" "ACTIVE" "$peering_state"

nat=$(g compute routers nats describe learning-nat --router learning-router --region "$REGION" --format=json)
expect "Cloud NAT allocation" "AUTO_ONLY" "$(jq -r '.natIpAllocateOption // empty' <<<"$nat")"

fw=$(g compute firewall-rules describe "${BASTION}-allow-iap-ssh" --format=json)
expect "firewall source range is IAP" "35.235.240.0/20" "$(jq -r '.sourceRanges // [] | join(",")' <<<"$fw")"
expect "firewall allows only tcp:22" "tcp:22" "$(jq -r '[.allowed[]? | .IPProtocol + ":" + (.ports // [] | join(","))] | join(" ")' <<<"$fw")"
expect "firewall target is the bastion SA" "$BASTION_SA" "$(jq -r '.targetServiceAccounts // [] | join(",")' <<<"$fw")"

# --- Cloud SQL -----------------------------------------------------------------
section "Cloud SQL (module-2)"
sql=$(g sql instances describe "$SQL_INSTANCE" --format=json)
if [[ -z "$sql" ]]; then
  bad "instance $SQL_INSTANCE not found"
else
  expect "state" "RUNNABLE" "$(jq -r '.state' <<<"$sql")"
  expect "version" "POSTGRES_17" "$(jq -r '.databaseVersion' <<<"$sql")"
  expect "public IP disabled" "false" "$(jq -r '.settings.ipConfiguration.ipv4Enabled' <<<"$sql")"
  expect "TLS required" "ENCRYPTED_ONLY" "$(jq -r '.settings.ipConfiguration.sslMode' <<<"$sql")"
  expect "attached to VPC" "$NETWORK" "$(jq -r '.settings.ipConfiguration.privateNetwork | split("/") | last' <<<"$sql")"
  private_ip=$(jq -r '.ipAddresses[]? | select(.type == "PRIVATE") | .ipAddress' <<<"$sql")
  if [[ "$private_ip" == 10.20.* ]]; then ok "private IP $private_ip from the PSA range"; else bad "private IP '$private_ip' not in 10.20.0.0/20"; fi
  expect "backups enabled" "true" "$(jq -r '.settings.backupConfiguration.enabled' <<<"$sql")"
  expect "point-in-time recovery" "true" "$(jq -r '.settings.backupConfiguration.pointInTimeRecoveryEnabled' <<<"$sql")"
  expect "deletion protection (API)" "true" "$(jq -r '.settings.deletionProtectionEnabled' <<<"$sql")"
  expect "IAM authentication flag" "on" "$(jq -r '.settings.databaseFlags[]? | select(.name == "cloudsql.iam_authentication") | .value' <<<"$sql")"
  expect "query insights" "true" "$(jq -r '.settings.insightsConfig.queryInsightsEnabled' <<<"$sql")"

  dbs=$(g sql databases list --instance "$SQL_INSTANCE" --format='value(name)')
  if grep -qx app <<<"$dbs"; then ok "database app exists"; else bad "database app missing"; fi

  users=$(g sql users list --instance "$SQL_INSTANCE" --format=json)
  expect "user postgres (built-in)" "BUILT_IN" "$(jq -r '.[] | select(.name == "postgres") | .type // "BUILT_IN"' <<<"$users")"
  expect "user $DB_IAM_USER (IAM SA)" "CLOUD_IAM_SERVICE_ACCOUNT" "$(jq -r --arg u "$DB_IAM_USER" '.[] | select(.name == $u) | .type' <<<"$users")"
fi

secret="${SQL_INSTANCE}-postgres-password"
expect "secret $secret has an enabled version" "ENABLED" \
  "$(g secrets versions list "$secret" --filter='state=ENABLED' --limit=1 --format='value(state)' | tr '[:lower:]' '[:upper:]')"

# --- Bastion ------------------------------------------------------------------
section "Bastion VM (module-2)"
vm=$(g compute instances describe "$BASTION" --zone "$ZONE" --format=json)
if [[ -z "$vm" ]]; then
  bad "VM $BASTION not found"
else
  expect "status" "RUNNING" "$(jq -r '.status' <<<"$vm")"
  expect "no external IP" "0" "$(jq -r '[.networkInterfaces[].accessConfigs[]?] | length' <<<"$vm")"
  expect "service account" "$BASTION_SA" "$(jq -r '.serviceAccounts[0].email' <<<"$vm")"
  expect "secure boot" "true" "$(jq -r '.shieldedInstanceConfig.enableSecureBoot' <<<"$vm")"
  meta() { jq -r --arg k "$1" '.metadata.items[]? | select(.key == $k) | .value' <<<"$vm"; }
  expect "OS Login enabled" "TRUE" "$(meta enable-oslogin)"
  expect "project SSH keys blocked" "TRUE" "$(meta block-project-ssh-keys)"

  connection=$(jq -r '.connectionName // empty' <<<"$sql")
  if [[ -n "$connection" ]] && meta startup-script | grep -qF "$connection"; then
    ok "startup script points the proxy at $connection"
  else
    bad "startup script does not use the real connection name (mock from the first plan?)"
  fi
fi

# --- Optional databases (deploy switch) ------------------------------------------
section "AlloyDB (module-3)"
alloy=$(g alloydb clusters describe learning-alloydb --region "$REGION" --format=json)
if [[ -z "$alloy" ]]; then
  skip "not deployed (deploy = false)"
else
  expect "cluster state" "READY" "$(jq -r '.state' <<<"$alloy")"
  expect "attached to VPC" "$NETWORK" "$(jq -r '.networkConfig.network | split("/") | last' <<<"$alloy")"
  expect "continuous backup (PITR)" "true" "$(jq -r '.continuousBackupConfig.enabled' <<<"$alloy")"
  instances=$(g alloydb instances list --cluster learning-alloydb --region "$REGION" --format=json)
  expect "primary state" "READY" "$(jq -r '.[] | select(.instanceType == "PRIMARY") | .state' <<<"$instances")"
  expect "read pool state" "READY" "$(jq -r '.[] | select(.instanceType == "READ_POOL") | .state' <<<"$instances")"
  expect "no public IP" "" "$(jq -r '[.[] | .publicIpAddress // empty] | join(",")' <<<"$instances")"
fi

section "Memorystore (module-5)"
redis=$(g redis instances describe learning-redis --region "$REGION" --format=json)
if [[ -z "$redis" ]]; then
  skip "Redis not deployed (deploy = false)"
else
  expect "Redis state" "READY" "$(jq -r '.state' <<<"$redis")"
  expect "Redis via PSA" "PRIVATE_SERVICE_ACCESS" "$(jq -r '.connectMode' <<<"$redis")"
  expect "Redis AUTH" "true" "$(jq -r '.authEnabled' <<<"$redis")"
  expect "Redis TLS" "SERVER_AUTHENTICATION" "$(jq -r '.transitEncryptionMode' <<<"$redis")"
  expect "Redis AUTH secret has an enabled version" "ENABLED" \
    "$(g secrets versions list learning-redis-auth --filter='state=ENABLED' --limit=1 --format='value(state)' | tr '[:lower:]' '[:upper:]')"
fi
memcached=$(g memcache instances describe learning-memcached --region "$REGION" --format=json)
if [[ -z "$memcached" ]]; then
  skip "Memcached not deployed (deploy = false)"
else
  expect "Memcached state" "READY" "$(jq -r '.state' <<<"$memcached")"
  expect "Memcached network" "$NETWORK" "$(jq -r '.authorizedNetwork | split("/") | last' <<<"$memcached")"
fi

section "Spanner and Firestore (module-6)"
spanner=$(g spanner instances describe learning-spanner --format=json)
if [[ -z "$spanner" ]]; then
  skip "Spanner not deployed (deploy = false)"
else
  expect "Spanner state" "READY" "$(jq -r '.state' <<<"$spanner")"
  check "Spanner database bets exists" g spanner databases describe bets --instance learning-spanner
fi
fs=$(g firestore databases describe --database='(default)' --format=json)
if [[ -z "$fs" ]]; then
  bad "Firestore (default) database missing"
else
  expect "Firestore Native mode" "FIRESTORE_NATIVE" "$(jq -r '.type' <<<"$fs")"
  expect "Firestore PITR" "POINT_IN_TIME_RECOVERY_ENABLED" "$(jq -r '.pointInTimeRecoveryEnablement' <<<"$fs")"
  expect "Firestore delete protection" "DELETE_PROTECTION_ENABLED" "$(jq -r '.deleteProtectionState' <<<"$fs")"
  indexes=$(g firestore indexes composite list --database='(default)' --format=json)
  expect "composite index on bets (user_id, created_at)" "user_id,created_at" \
    "$(jq -r '[.[] | select(.name | contains("/collectionGroups/bets/")) | .fields[] | .fieldPath | select(. != "__name__")] | join(",")' <<<"$indexes")"
fi

section "Access (module-4)"
entitlement=$(g pam entitlements describe db-admin --location global --format=json)
if [[ -z "$entitlement" ]]; then
  skip "PAM entitlement db-admin not created (no organization or no db_operators in 1-bootstrap)"
else
  expect "PAM entitlement db-admin" "AVAILABLE" "$(jq -r '.state' <<<"$entitlement")"
fi
gke=$(g container clusters describe learning-gke --region "$REGION" --format=json)
if [[ -z "$gke" ]]; then
  skip "GKE not deployed (deploy = false)"
else
  expect "GKE state" "RUNNING" "$(jq -r '.status' <<<"$gke")"
  expect "GKE Autopilot" "true" "$(jq -r '.autopilot.enabled' <<<"$gke")"
  expect "GKE Workload Identity pool" "${PROJECT}.svc.id.goog" "$(jq -r '.workloadIdentityConfig.workloadPool' <<<"$gke")"
  expect "GKE private nodes" "true" "$(jq -r '.privateClusterConfig.enablePrivateNodes' <<<"$gke")"
  expect "GKE IP endpoints off (DNS endpoint only)" "false" "$(jq -r '.controlPlaneEndpointsConfig.ipEndpointsConfig.enabled' <<<"$gke")"
  expect "GKE node SA" "gke-nodes@${PROJECT}.iam.gserviceaccount.com" "$(jq -r '.autoscaling.autoprovisioningNodePoolDefaults.serviceAccount' <<<"$gke")"
  wi=$(g iam service-accounts get-iam-policy "learning-app@${PROJECT}.iam.gserviceaccount.com" --format=json)
  if jq -e --arg m "serviceAccount:${PROJECT}.svc.id.goog[app/app]" \
    '.bindings[] | select(.role == "roles/iam.workloadIdentityUser") | .members[] | select(. == $m)' <<<"$wi" >/dev/null; then
    ok "KSA app/app can act as learning-app"
  else
    bad "KSA app/app has no workloadIdentityUser on learning-app"
  fi
fi

section "Monitoring (module-7)"
policies=$(g monitoring policies list --format='value(displayName)')
for p in "Cloud SQL instance is down" "Cloud SQL learning-pg: connections above 80% of max_connections" \
  "Postgres transaction ID utilization above 50%" "Redis memory above 80%"; do
  if grep -qxF "$p" <<<"$policies"; then ok "alert policy: $p"; else bad "alert policy missing: $p"; fi
done
if g monitoring dashboards list --format='value(displayName)' | grep -qx "Postgres health"; then
  ok "dashboard Postgres health"
else
  bad "dashboard Postgres health missing"
fi
channels=$(curl -sf -H "Authorization: Bearer $(gcloud auth print-access-token 2>/dev/null)" \
  "https://monitoring.googleapis.com/v3/projects/${PROJECT}/notificationChannels" | jq -r '.notificationChannels[]?.displayName')
if grep -qx "db-alerts" <<<"$channels"; then
  ok "notification channel db-alerts"
else
  skip "notification channel db-alerts not created (alert_email empty in 1-bootstrap)"
fi

# --- End to end -------------------------------------------------------------------
if $E2E; then
  section "End to end: IAP SSH -> Auth Proxy -> Cloud SQL"
  remote='systemctl is-active --quiet cloud-sql-proxy && echo PROXY_OK;
psql "host=127.0.0.1 dbname=app user='"$DB_IAM_USER"'" -tAc "select current_user, split_part(version(), \" \", 2)"'
  out=$(gcloud compute ssh "$BASTION" --project "$PROJECT" --zone "$ZONE" --tunnel-through-iap \
    --quiet --command "$remote" 2>&1)
  if grep -q PROXY_OK <<<"$out"; then ok "cloud-sql-proxy service is active"; else bad "cloud-sql-proxy is not active"; fi
  if grep -q "^${DB_IAM_USER}|17" <<<"$out"; then
    ok "psql signed in as $DB_IAM_USER, PostgreSQL 17"
  else
    bad "psql failed:"
    sed 's/^/      /' <<<"$out" | tail -5
  fi
fi

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[[ $fail -eq 0 ]]
