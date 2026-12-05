#!/usr/bin/env bash
# Local cluster + app.
#   bash deploy/local/up.sh          create cluster if missing, then `tilt up` (interactive dev loop)
#   bash deploy/local/up.sh --ci     create cluster if missing, `tilt ci` (build, deploy, wait ready, exit), smoke-check
#   bash deploy/local/up.sh --down   delete the cluster
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
cd "$ROOT"
CLUSTER=rankforge
CTX="k3d-$CLUSTER"
NS=app

need() { command -v "$1" >/dev/null || { echo "up.sh: $1 not found (run bash scripts/doctor.sh)" >&2; exit 1; }; }
for t in docker k3d kubectl tilt helm gcloud; do need "$t"; done
docker info >/dev/null 2>&1 || { echo "up.sh: Docker is not running; start Docker Desktop" >&2; exit 1; }

if [ "${1:-}" = "--down" ]; then
  k3d cluster delete "$CLUSTER"
  exit 0
fi

if ! k3d cluster list -o json | grep -q "\"name\":\"$CLUSTER\""; then
  echo "up.sh: creating k3d cluster '$CLUSTER'"
  k3d cluster create --config deploy/local/k3d.yaml --wait
fi
kubectl config use-context "$CTX" >/dev/null
bash deploy/platform.sh local          # Traefik, cert-manager, namespaces, local HTTPS certificate
bash deploy/secrets/apply.sh local # decrypt and load the secrets for this environment

P="$(gcloud config get-value project 2>/dev/null || true)"
[ -n "$P" ] || { echo "up.sh: no gcloud project set (gcloud config set project <id>)" >&2; exit 1; }
# Each new cluster archives into its own folder: barman refuses a folder holding another cluster's WAL.
SERVER="pg-$(kubectl --context "$CTX" get namespace kube-system -o jsonpath='{.metadata.uid}' | cut -c1-8)"
helm upgrade --install postgres deploy/helm/postgres --kube-context "$CTX" --namespace data \
  --set backups.destinationPath="gs://$P-dev-backups/local" --set backups.serverName="$SERVER" \
  --wait --timeout 10m >/dev/null
kubectl --context "$CTX" -n data wait cluster/pg --for=condition=Ready --timeout=10m >/dev/null
echo "up.sh: postgres ready (WAL archiving to gs://$P-dev-backups/local/$SERVER)"

# Metrics and alerts (F0.8). After the secrets: Alertmanager mounts the Discord webhook from SOPS.
MONITORING_CHART=94.5.0  # kube-prometheus-stack: Prometheus, Alertmanager, Grafana
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack --version "$MONITORING_CHART" \
  --kube-context "$CTX" --namespace observability -f deploy/helm/observability/stack-values.yaml \
  --wait --timeout 10m >/dev/null
echo "up.sh: monitoring ready (Grafana: kubectl -n observability port-forward svc/monitoring-grafana 13001:80)"
# Our PodMonitor + alert rules. apiMissingAlerts=false: Tilt deploys the api later (or not at all).
helm upgrade --install rankforge-observability deploy/helm/observability --kube-context "$CTX" \
  --namespace observability --set apiMissingAlerts=false --wait --timeout 5m >/dev/null

kubectl config set-context --current --namespace "$NS" >/dev/null

if [ "${1:-}" != "--ci" ]; then exec tilt up; fi

tilt ci --timeout 15m

# Smoke check through the ingress over HTTPS, verified against the cluster's local CA.
ca="$(mktemp)"; trap 'rm -f "$ca"' EXIT
kubectl -n edge get secret local-ca -o jsonpath='{.data.ca\.crt}' | base64 -d > "$ca"
c=(-fsS --cacert "$ca" --resolve rankforge.localhost:8443:127.0.0.1)
# Windows curl (Schannel) cannot check revocation for a private CA, so check it best-effort.
v="$(curl -V)"; case "$v" in *[Ss]channel*) c+=(--ssl-revoke-best-effort);; esac
base="https://rankforge.localhost:8443"
for i in $(seq 1 30); do
  if curl "${c[@]}" "$base/healthz" >/dev/null 2>&1; then break; fi
  sleep 2
done
curl "${c[@]}" "$base/healthz" | grep -q '"ok"' \
  || { echo "up.sh: API /healthz not reachable over HTTPS" >&2; exit 1; }
curl "${c[@]}" "$base/" | grep -q 'RankForge AI' \
  || { echo "up.sh: web page not reachable over HTTPS" >&2; exit 1; }
redirect="$(curl -sS -o /dev/null -w '%{http_code} %{redirect_url}' --resolve rankforge.localhost:8080:127.0.0.1 http://rankforge.localhost:8080/)"
case "$redirect" in 30[1278]" https://rankforge.localhost"*) ;; *) echo "up.sh: HTTP does not redirect to HTTPS ($redirect)" >&2; exit 1;; esac
echo "up.sh: ok (api and web healthy at $base; HTTP redirects to HTTPS)"
