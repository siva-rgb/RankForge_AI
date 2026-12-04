#!/usr/bin/env bash
# Restore drill (F0.5): proves the backups bring the database back within RPO 5 min / RTO 4 h,
# and that they are in India. The live cluster only gains one marker row (schema "drill", outside
# the app's schema so Alembic never sees it); the restore runs in a throwaway namespace that is
# deleted at the end, together with the drill's Backup object.
#   bash deploy/checks/restore-drill.sh local        (staging/prod: task G1)
set -euo pipefail

ENV="${1:-}"
[ "$ENV" = local ] || { echo "usage: restore-drill.sh local   (staging/prod: task G1)" >&2; exit 2; }
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
k()   { kubectl --context k3d-rankforge "$@"; }
ok()  { echo "ok   $*"; }
die() { echo "FAIL $*" >&2; exit 1; }

RPO=$((5 * 60)); RTO=$((4 * 3600))
P="$(gcloud config get-value project 2>/dev/null || true)"; [ -n "$P" ] || die "no gcloud project set"
export SOPS_AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
NS="restore-drill-$(date +%s)"
B=""
cleanup() {
  k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
  [ -z "$B" ] || k -n data delete backup "$B" --ignore-not-found >/dev/null 2>&1 || true
}
trap cleanup EXIT

# 1. The backups bucket is in India and private.
bash "$ROOT/deploy/checks/storage.sh" dev backups >/dev/null || die "backups bucket check failed (run deploy/checks/storage.sh dev backups)"
ok "backups bucket is in India and private"

# 2. What to restore: the live cluster's image, its folder in the bucket, and its current primary
#    (after a failover the primary is no longer pg-1).
IMAGE="$(k -n data get cluster pg -o jsonpath='{.spec.imageName}')" || die "cannot read cluster pg (is the local cluster up?)"
SERVER="$(k -n data get cluster pg -o jsonpath='{.spec.plugins[0].parameters.serverName}')"
PRIMARY="$(k -n data get cluster pg -o jsonpath='{.status.currentPrimary}')"
[ -n "$SERVER" ] || die "cluster pg has no serverName parameter (rerun deploy/local/up.sh)"
[ -n "$PRIMARY" ] || die "cluster pg has no current primary"
sql() { k -n data exec "$PRIMARY" -c postgres -- psql -d rankforge -v ON_ERROR_STOP=1 -tAc "$1"; }

# 3. A fresh base backup, so the drill never depends on the daily schedule.
#    Poll the phase: "failed" must stop the drill at once, not after the 15-minute timeout.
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
t0=$(date +%s)
while :; do
  phase="$(k -n data get backup "$B" -o jsonpath='{.status.phase}' 2>/dev/null || true)"
  case "$phase" in
    completed) break ;;
    failed) die "base backup $B failed: $(k -n data get backup "$B" -o jsonpath='{.status.error}')" ;;
  esac
  (( $(date +%s) - t0 < 900 )) || die "base backup $B not completed within 15 minutes (phase: ${phase:-none})"
  sleep 5
done
ok "base backup $B completed"

# 4. RPO: a marker row written after the backup; archive_timeout must ship its WAL file within the RPO.
TOKEN="drill-$(date +%s)-$RANDOM"
sql "create schema if not exists drill; create table if not exists drill.restore_drill (token text primary key, at timestamptz not null default now())" >/dev/null \
  || die "cannot create the marker table on $PRIMARY"
sql "insert into drill.restore_drill (token) values ('$TOKEN')" >/dev/null || die "cannot write the marker row"
WAL="$(sql "select pg_walfile_name(pg_current_wal_insert_lsn())")" || die "cannot read the current WAL file"
t0=$(date +%s)
while :; do
  last="$(sql "select coalesce(last_archived_wal, '') from pg_stat_archiver")" || die "cannot read pg_stat_archiver"
  seg="${last%%.*}"   # "…07.00000028.backup" -> "…07": a .backup label doesn't mean segment 07 itself is archived
  if [[ "$seg" > "$WAL" || "$last" == "$WAL" ]]; then break; fi
  # keep waiting a minute past the RPO, so a miss reports how late it was
  (( $(date +%s) - t0 < RPO + 60 )) || die "WAL $WAL not archived within the RPO (last archived: ${last:-none})"
  sleep 10
done
waited=$(( $(date +%s) - t0 ))
(( waited <= RPO )) || die "marker's WAL $WAL archived after ${waited}s: RPO ${RPO}s missed"
ok "marker's WAL $WAL archived after ${waited}s (RPO ${RPO}s)"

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
RESTORED="$(k -n "$NS" get cluster pg-restore -o jsonpath='{.status.currentPrimary}')"
COUNT="$(k -n "$NS" exec "$RESTORED" -c postgres -- \
  psql -d rankforge -v ON_ERROR_STOP=1 -tAc \
  "SELECT COUNT(*) FROM drill.restore_drill WHERE token = '$TOKEN'")" \
  || die "cannot query the restored copy ($RESTORED)"

[ "$COUNT" = "1" ] || die "marker $TOKEN missing from the restored copy"
ok "marker restored (WAL replay works)"

echo "restore-drill.sh: ok (RPO and RTO met; restore took ${took}s)"
