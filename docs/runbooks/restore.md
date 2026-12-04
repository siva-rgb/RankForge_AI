# Runbook: restore Postgres from backup

**Targets:** RPO 5 minutes (at most 5 minutes of writes lost), RTO 4 hours (database back within 4 hours).
**Proved by:** `bash deploy/checks/restore-drill.sh local` (gate `restore-local`). Staging and prod drills: task G1.

## What exists

| Piece | Where |
|---|---|
| Live cluster | `Cluster/pg` in namespace `data` ([chart](../../deploy/helm/postgres/)) |
| Backups | `gs://<project>-dev-backups/local/<serverName>/`: `base/` (daily base backups) and `wals/` (WAL, shipped at least every 2 min by `archive_timeout`, leaving 3 min of the 5-min RPO for the upload) |
| Folder name | `serverName` = `pg-` + the first 8 characters of the `kube-system` namespace UID. Each new cluster gets a new, empty folder, because barman refuses to archive into a folder holding another cluster's WAL. |
| Key | `deploy/secrets/local/backups-gcs.enc.yaml` (SOPS), Secret `backups-gcs`, key `gcs.json`, SA `rf-dev-backups` |
| Retention | 14 days of base backups and WAL |
| Owner password | SOPS only: `pg-owner` (namespace `data`, read by the operator via `bootstrap.initdb.secret` and `managed.roles`) and `db` (namespace `app`, `DATABASE_URL`). CloudNativePG generates no `pg-app` secret. **Rotation:** put the new password in both files, then run `deploy/secrets/apply.sh`. The operator changes the role, and the app picks it up on restart. |
| Drill marker | table `drill.restore_drill`: its own schema, so Alembic never sees it |

Find the folder of the cluster you lost:
```bash
kubectl -n data get cluster pg -o jsonpath='{.spec.plugins[0].parameters.serverName}'   # if the cluster still exists
gcloud storage ls gs://<project>-dev-backups/local/                                       # otherwise: list the folders, newest WAL wins
```

## Restore (cluster lost or data damaged)

1. **Stop writers.** Scale the API and workers to 0, so nothing writes to a database you are about to replace.
2. **Namespace and key.** Restore into a new namespace, or into `data` once the broken `pg` is deleted. The key comes from SOPS:
   ```bash
   sops -d deploy/secrets/local/backups-gcs.enc.yaml | sed "s/namespace: data$/namespace: <ns>/" | kubectl apply -f -
   ```
3. **ObjectStore** pointing at the same bucket and folder:
   ```bash
   helm template restore deploy/helm/postgres --set backups.destinationPath="gs://<project>-dev-backups/local" \
     --set backups.serverName="<old serverName>" -s templates/objectstore.yaml | kubectl -n <ns> apply -f -
   ```
4. **Cluster with `bootstrap.recovery`.** Use the manifest in step 5 of [restore-drill.sh](../../deploy/checks/restore-drill.sh): `source: origin`, `externalClusters` with the plugin and the **old** `serverName`. **No `plugins:` section**, so the restored copy never writes into the old cluster's folder. To stop before damage happened, add `recoveryTarget: {targetTime: "<UTC timestamp>"}` under `recovery`.
5. **Wait:** `kubectl -n <ns> wait cluster/<name> --for=condition=Ready --timeout=4h`.
6. **Check:** row counts on key tables, and `select extversion from pg_extension where extname='vector'`.
7. **Resume archiving.** To make the restored cluster the live one, add the `plugins:` section with a **new** `serverName` (never the old one), take a base backup at once, then point the apps at it and scale them up.

## Drill results

| Date | Env | WAL archived after | Restore took | Result |
|---|---|---|---|---|
| 2026-12-03 | local | 287 s (RPO 300 s) | 78 s (RTO 14 400 s) | ok: marker written after the base backup was present, so WAL replay works |
