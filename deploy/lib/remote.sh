# Shared helpers for scripts that talk to a GCP environment (staging/prod). Source, don't run.
#   env_outputs <env>     sets IP, HOST, INSTANCE, ZONE, PROJECT from Terraform state (read only)
#   remote_connect <env>  env_outputs + kubeconfig + IAP tunnel to the Kubernetes API; exports KUBECONFIG.
#                         It sets the EXIT trap (closes the tunnel, removes temp files); callers that
#                         need their own EXIT trap must call _remote_cleanup from it.

env_outputs() {
  local env="$1" root
  root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
  PROJECT="${RANKFORGE_GCP_PROJECT:-$(gcloud config get-value project 2>/dev/null || true)}"
  [ -n "$PROJECT" ] || { echo "set RANKFORGE_GCP_PROJECT or 'gcloud config set project <id>'" >&2; return 1; }
  local bucket="${RANKFORGE_TF_STATE_BUCKET:-$PROJECT-tfstate}"
  export TF_DATA_DIR="${TMPDIR:-/tmp}/rankforge-tf-$env"
  _tf() { terraform -chdir="$root/deploy/terraform/envs/$env" "$@"; }
  _tf init -input=false -reconfigure -backend-config="bucket=$bucket" >/dev/null
  IP="$(_tf output -raw ingress_ip 2>/dev/null || true)"
  [ -n "$IP" ] || { echo "$env is not created yet (no ingress_ip in Terraform state)" >&2; return 1; }
  INSTANCE="$(_tf output -raw instance_name)"; ZONE="$(_tf output -raw zone)"
  HOST="${IP//./-}.sslip.io"            # temporary hostname until a domain exists (DEC-TEMP-DOMAIN)
}

_tunnel_close() {
  [ -n "${_TUNNEL_PID:-}" ] || return 0
  local winpid; winpid="$(cat "/proc/$_TUNNEL_PID/winpid" 2>/dev/null || true)"
  # Windows: kill the whole native process tree first (gcloud runs python.exe under the wrapper);
  # killing the MSYS wrapper first would orphan it and leave the local port bound.
  if [ -n "$winpid" ]; then taskkill //F //T //PID "$winpid" >/dev/null 2>&1 || true; fi
  kill "$_TUNNEL_PID" 2>/dev/null || true
  _TUNNEL_PID=""
}

_remote_cleanup() {
  _tunnel_close
  [ -z "${KUBECONFIG:-}" ] || rm -f "$KUBECONFIG.tmp"
  [ -z "${_TUNNEL_LOG:-}" ] || rm -f "$_TUNNEL_LOG"
}

_fetch_kubeconfig() {
  echo "fetching kubeconfig from $INSTANCE over IAP (first time may ask to create an SSH key)" >&2
  local old_umask; old_umask="$(umask)"; umask 077
  gcloud compute ssh "$INSTANCE" --zone "$ZONE" --project "$PROJECT" --tunnel-through-iap \
    --strict-host-key-checking=no --command "sudo cat /etc/rancher/k3s/k3s.yaml" \
    | tr -d '\r' | sed "s#https://127.0.0.1:6443#https://127.0.0.1:$1#" > "$KUBECONFIG.tmp" || true
  umask "$old_umask"
  grep -q "127.0.0.1:$1" "$KUBECONFIG.tmp" || { rm -f "$KUBECONFIG.tmp"; echo "could not read kubeconfig" >&2; return 1; }
  mv "$KUBECONFIG.tmp" "$KUBECONFIG"; chmod 600 "$KUBECONFIG"
}

_api_ready() {
  local i
  for i in $(seq 1 "$1"); do
    kubectl get --raw /readyz >/dev/null 2>&1 && return 0
    sleep 2
  done
  return 1
}

remote_connect() {
  local env="$1" port
  env_outputs "$env"
  case "$env" in staging) port=16443;; prod) port=16444;; esac
  local dir="$HOME/.config/rankforge"; mkdir -p "$dir"
  export KUBECONFIG="$dir/kube-$env.yaml"
  trap _remote_cleanup EXIT
  _TUNNEL_LOG="$(mktemp)"
  gcloud compute start-iap-tunnel "$INSTANCE" 6443 --local-host-port="127.0.0.1:$port" \
    --zone "$ZONE" --project "$PROJECT" >"$_TUNNEL_LOG" 2>&1 &
  _TUNNEL_PID=$!
  local fresh=0
  if [ ! -s "$KUBECONFIG" ] || ! grep -q "127.0.0.1:$port" "$KUBECONFIG"; then
    _fetch_kubeconfig "$port"; fresh=1
  fi
  _api_ready 30 && return 0
  if [ "$fresh" = 0 ]; then           # the VM may have been rebuilt: cached credentials are stale
    echo "cached kubeconfig rejected; fetching a fresh one" >&2
    _fetch_kubeconfig "$port" && _api_ready 15 && return 0
  fi
  echo "Kubernetes API of $env not reachable through the IAP tunnel. Tunnel log:" >&2
  cat "$_TUNNEL_LOG" >&2
  return 1
}
