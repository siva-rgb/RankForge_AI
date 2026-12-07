#!/usr/bin/env bash
# Smoke check (F0.9): the deployed app is the commit we think it is, and it answers over HTTPS.
#   bash deploy/checks/smoke.sh local [path]       (staging/prod: CD, task G1)
#   1. /healthz answers "status":"ok"
#   2. /version reports "sha":<the expected commit>: git HEAD, or $EXPECT_SHA if set (rollback.sh uses it)
#   3. [path] (default /) answers 200; for / the page must contain "RankForge AI"
# Retries for up to 60 s, so it can run straight after a deploy.
set -euo pipefail

ENV="${1:-}"
[ "$ENV" = local ] || { echo "usage: smoke.sh local [path]   (staging/prod: task G1)" >&2; exit 2; }
P="${2:-/}"
[[ "$P" == /* ]] || { echo "smoke.sh: path must start with /, got '$P'" >&2; exit 2; }
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=deploy/env/local.env
. "$ROOT/deploy/env/$ENV.env"
ok()  { echo "ok   $*"; }
die() { echo "FAIL $*" >&2; exit 1; }

EXPECT="${EXPECT_SHA:-$(git -C "$ROOT" rev-parse HEAD)}"
[[ "$EXPECT" =~ ^[0-9a-f]{40}$ ]] || die "EXPECT_SHA must be a full 40-character commit id, got '$EXPECT'"

# HTTPS exactly as a browser sees it, verified against the local cluster's CA (no -k).
ca="$(mktemp)"; trap 'rm -f "$ca"' EXIT
kubectl --context "$KUBE_CONTEXT" -n edge get secret local-ca -o jsonpath='{.data.ca\.crt}' | base64 -d > "$ca" \
  || die "cannot read the local CA (is the cluster up?)"
[ -s "$ca" ] || die "the local CA (secret edge/local-ca, key ca.crt) is empty"
host="${BASE_URL#https://}"; host="${host%%:*}"; port="${BASE_URL##*:}"
c=(-sS --max-time 10 --cacert "$ca" --resolve "$host:$port:127.0.0.1")
# Windows curl (Schannel) cannot check revocation for a private CA, so check it best-effort.
v="$(curl -V)"; case "$v" in *[Ss]channel*) c+=(--ssl-revoke-best-effort);; esac
get() { curl "${c[@]}" "$BASE_URL$1"; }   # prints the body; fails on a connection/TLS error

# ---- YOUR PART A ---------------------------------------------------------------------------
# 1 + 2, with retries: up to 60 s, every 3 s, until /healthz contains "ok" AND /version contains $EXPECT.
#   - inside the loop: health="$(get /healthz 2>/dev/null || true)"  and the same for version
#     (|| true: during a rollout a request can fail; that's a "not yet", not a FAIL)
#   - both good -> break
#   - 60 s passed -> die with what it last saw, e.g.
#       die "$BASE_URL runs '${version:-nothing}', expected sha $EXPECT"
# After the loop: ok "healthy; /version is ${EXPECT:0:7}"
# ---------------------------------------------------------------------------------------------
t0=$(date +%s)
while :; do
  health="$(get /healthz 2>/dev/null || true)"   # a failed request during a rollout = "not yet"
  version="$(get /version 2>/dev/null || true)"
  [[ "$health" == *'"status":"ok"'* && "$version" == *"\"sha\":\"$EXPECT\""* ]] && break
  (( $(date +%s) - t0 < 60 )) || die "$BASE_URL runs '${version:-nothing}', expected sha $EXPECT (health: '${health:-no answer}')"
  sleep 3
done
ok "healthy; /version is ${EXPECT:0:7}"


# ---- YOUR PART B ---------------------------------------------------------------------------
# 3. The path: HTTP status must be 200.
#   - status: curl "${c[@]}" -o /dev/null -w '%{http_code}' "$BASE_URL$P"   (|| die on a curl error)
#   - not 200 -> die "$P answered <status>"
#   - if P is "/": the page body (get /) must contain "RankForge AI", else die "the web page ..."
# Then: ok "$P answers 200"
# ---------------------------------------------------------------------------------------------
status="$(curl "${c[@]}" -o /dev/null -w '%{http_code}' "$BASE_URL$P")" || die "cannot reach $BASE_URL$P"
[ "$status" = 200 ] || die "$P answered $status"
if [ "$P" = / ]; then
  [[ "$(get /)" == *"RankForge AI"* ]] || die "the web page at / does not contain 'RankForge AI'"
fi
ok "$P answers 200"


echo "smoke.sh: ok ($ENV runs ${EXPECT:0:7} and serves $P)"
