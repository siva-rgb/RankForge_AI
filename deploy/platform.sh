#!/usr/bin/env bash
# Installs the cluster baseline (F0.4): Traefik + cert-manager in "edge", the TDD §17.1 namespaces,
# certificate issuers, and the site certificate.
# CloudNativePG + Barman Cloud plugin in cnpg-system.
#   bash deploy/platform.sh local      k3d cluster, self-signed local CA, host rankforge.localhost
#   bash deploy/platform.sh staging    GCP VM from Terraform, Let's Encrypt, host <ip>.sslip.io
#   bash deploy/platform.sh prod       same, production
# For staging/prod, the Kubernetes API is reached only through an IAP tunnel (never public).
# The kubeconfig is kept outside the repo in ~/.config/rankforge/kube-<env>.yaml.
set -euo pipefail

TRAEFIK_CHART=43.0.0
CERT_MANAGER_CHART=v1.21.3
CNPG_CHART=0.29.2         # CloudNativePG operator 1.30.2
BARMAN_PLUGIN_CHART=0.9.0 # Barman Cloud Plugin v0.16.0 (needs cert-manager; must share the operator's namespace)

ENV="${1:-}"
case "$ENV" in local|staging|prod) ;; *) echo "usage: platform.sh local|staging|prod" >&2; exit 2;; esac
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
CHART="$ROOT/deploy/helm/platform"
# shellcheck source=deploy/lib/remote.sh
. "$ROOT/deploy/lib/remote.sh"

if [ "$ENV" = local ]; then
  KUBECTX=(--kube-context k3d-rankforge); KCTX=(--context k3d-rankforge)
  HOST=rankforge.localhost; ISSUER=local-ca
else
  remote_connect "$ENV"           # sets KUBECONFIG, HOST; opens the IAP tunnel (closed on exit)
  KUBECTX=(); KCTX=(); ISSUER=letsencrypt
fi

helm repo add traefik https://traefik.github.io/charts --force-update >/dev/null
helm repo add jetstack https://charts.jetstack.io --force-update >/dev/null
helm repo add cnpg https://cloudnative-pg.github.io/charts --force-update >/dev/null
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts --force-update >/dev/null  # used by up.sh (F0.8)

echo "platform.sh: cert-manager $CERT_MANAGER_CHART"
helm upgrade --install cert-manager jetstack/cert-manager "${KUBECTX[@]}" --version "$CERT_MANAGER_CHART" \
  --namespace edge --create-namespace -f "$CHART/cert-manager-values.yaml" --wait --timeout 10m >/dev/null

echo "platform.sh: cloudnative-pg $CNPG_CHART, barman-cloud plugin $BARMAN_PLUGIN_CHART"
helm upgrade --install cnpg cnpg/cloudnative-pg "${KUBECTX[@]}" --version "$CNPG_CHART" \
  --namespace cnpg-system --create-namespace --wait --timeout 10m >/dev/null
helm upgrade --install plugin-barman-cloud cnpg/plugin-barman-cloud "${KUBECTX[@]}" --version "$BARMAN_PLUGIN_CHART" \
  --namespace cnpg-system --wait --timeout 10m >/dev/null

echo "platform.sh: traefik $TRAEFIK_CHART"
helm upgrade --install traefik traefik/traefik "${KUBECTX[@]}" --version "$TRAEFIK_CHART" \
  --namespace edge -f "$CHART/traefik-values.yaml" --wait --timeout 10m >/dev/null

echo "platform.sh: namespaces, issuer ($ISSUER), certificate for $HOST"
helm upgrade --install platform "$CHART" "${KUBECTX[@]}" --namespace edge \
  --set host="$HOST" --set issuer="$ISSUER" --wait --timeout 5m >/dev/null

kubectl "${KCTX[@]}" -n edge wait certificate/rankforge --for=condition=Ready --timeout=5m >/dev/null \
  || { kubectl "${KCTX[@]}" -n edge describe certificate rankforge >&2; exit 1; }
echo "platform.sh: ok ($ENV: https://$HOST)"
