#!/usr/bin/env bash
# Restore drill (F0.5): proves the backups bring the database back within RPO 5 min / RTO 4 h,
# and that they are in India. The live cluster only gains one marker row; the restore runs in a
# throwaway namespace that is deleted at the end.
#   bash deploy/checks/restore-drill.sh local        (staging/prod: task G1)
set -euo pipefail

ENV="${1:-}"
[ "$ENV" = local ] || { echo "usage: restore-drill.sh local   (staging/prod: task G1)" >&2; exit 2; }
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
k()   { kubectl --context k3d-rankforge "$@"; }
sql() { k -n data exec pg-1 -c postgres -- psql -d rankforge -v ON_ERROR_STOP=1 -tAc "$1"; }
ok()  { echo "ok   $*"; }
die() { echo "FAIL $*" >&2; exit 1; }

RPO=$((5 * 60)); RTO=$((4 * 3600))
P="$(gcloud config get-value project 2>/dev/null || true)"; [ -n "$P" ] || die "no gcloud project set"
export SOPS_AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
NS="restore-drill-$(date +%s)"
trap 'k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true' EXIT

# 1. The backups bucket is in India and private.
bash "$ROOT/deploy/checks/storage.sh" dev backups >/dev/null || die "backups bucket check failed (run deploy/checks/storage.sh dev backups)"
ok "backups bucket is in India and private"

# 2. What to restore: the live cluster's image and its folder in the bucket.
IMAGE="$(k -n data get cluster pg -o jsonpath='{.spec.imageName}')"
SERVER="$(k -n data get cluster pg -o jsonpath='{.spec.plugins[0].parameters.serverName}')"
[ -n "$SERVER" ] || die "cluster pg has no serverName parameter (rerun deploy/local/up.sh)"

# 3. A fresh base backup, so the drill never depends on the daily schedule.
B="drill-$(date +%s)"
k -n data apply -f - >/dev/null <<EOF
apiVersion: postgresql.cnpg.io/v1
kind: Backup
metadata:
  name: $B
spec:
  cluster:
    name: pg
  method: plugin
  pluginConfiguration:
    name: barman-cloud.cloudnative-pg.io
EOF
k -n data wait "backup/$B" --for=jsonpath='{.status.phase}'=completed --timeout=15m >/dev/null \
  || die "base backup $B did not complete: $(k -n data get backup "$B" -o jsonpath='{.status.error}')"
ok "base backup $B completed"

# 4. RPO: a marker row written after the backup; archive_timeout must ship its WAL file within 5 minutes.
TOKEN="drill-$(date +%s)-$RANDOM"
sql "create table if not exists restore_drill (token text primary key, at timestamptz not null default now())" >/dev/null
sql "insert into restore_drill (token) values ('$TOKEN')" >/dev/null
WAL="$(sql "select pg_walfile_name(pg_current_wal_insert_lsn())")"
t0=$(date +%s)
while :; do
  last="$(sql "select coalesce(last_archived_wal, '') from pg_stat_archiver")"
  seg="${last%%.*}"   # "…07.00000028.backup" -> "…07": a .backup label doesn't mean segment 07 itself is archived
  if [[ "$seg" > "$WAL" || "$last" == "$WAL" ]]; then break; fi
  (( $(date +%s) - t0 < RPO + 60 )) || die "WAL $WAL not archived within the RPO (last archived: ${last:-none})"
  sleep 10
done
ok "marker's WAL $WAL archived after $(( $(date +%s) - t0 ))s (RPO ${RPO}s)"

# 5. RTO: restore base backup + WAL into a throwaway namespace, and time it.
k create namespace "$NS" >/dev/null
# The key comes from SOPS, as it would after losing the whole cluster.
sops -d "$ROOT/deploy/secrets/local/backups-gcs.enc.yaml" | sed "s/namespace: data$/namespace: $NS/" | k apply -f - >/dev/null
helm template drill "$ROOT/deploy/helm/postgres" --set backups.destinationPath="gs://$P-dev-backups/local" \
  --set backups.serverName="$SERVER" -s templates/objectstore.yaml | k -n "$NS" apply -f - >/dev/null
t0=$(date +%s)

# No plugins: section: a restored copy must never archive into the live cluster's folder.
k -n "$NS" apply -f - >/dev/null <<EOF
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: pg-restore
spec:
  imageName: "$IMAGE"
  instances: 1
  storage:
    size: 5Gi
  bootstrap:
    recovery:
      source: origin
  externalClusters:
    - name: origin
      plugin:
        name: barman-cloud.cloudnative-pg.io
        parameters:
          barmanObjectName: backups
          serverName: "$SERVER"
EOF

k -n "$NS" wait cluster/pg-restore --for=condition=Ready --timeout="${RTO}s" >/dev/null || die "restore not ready within the RTO"
took=$(( $(date +%s) - t0 ))
ok "restored into $NS in ${took}s (RTO ${RTO}s)"

# 6. The marker written after the base backup must be in the restored copy: that proves WAL replay.
COUNT="$(k -n "$NS" exec pg-restore-1 -c postgres -- \
  psql -d rankforge -v ON_ERROR_STOP=1 -tAc \
  "SELECT COUNT(*) FROM restore_drill WHERE token = '$TOKEN'")"

[ "$COUNT" = "1" ] && ok "marker restored (WAL replay works)" || die "marker $TOKEN missing from the restored copy"

echo "restore-drill.sh: ok (RPO and RTO met; restore took ${took}s)"
