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
NS=rankforge

need() { command -v "$1" >/dev/null || { echo "up.sh: $1 not found (run bash scripts/doctor.sh)" >&2; exit 1; }; }
for t in docker k3d kubectl tilt helm; do need "$t"; done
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
kubectl get namespace "$NS" >/dev/null 2>&1 || kubectl create namespace "$NS" >/dev/null
kubectl config set-context --current --namespace "$NS" >/dev/null

if [ "${1:-}" != "--ci" ]; then exec tilt up; fi

tilt ci --timeout 15m

# Smoke check through the ingress, exactly as a browser would reach it.
base="http://rankforge.localhost:8080"
for i in $(seq 1 30); do
  if curl -fsS --resolve rankforge.localhost:8080:127.0.0.1 "$base/healthz" >/dev/null 2>&1; then break; fi
  sleep 2
done
curl -fsS --resolve rankforge.localhost:8080:127.0.0.1 "$base/healthz" | grep -q '"ok"' \
  || { echo "up.sh: API /healthz not reachable through ingress" >&2; exit 1; }
curl -fsS --resolve rankforge.localhost:8080:127.0.0.1 "$base/" | grep -q 'RankForge AI' \
  || { echo "up.sh: web page not reachable through ingress" >&2; exit 1; }
echo "up.sh: ok (api and web healthy at $base)"
