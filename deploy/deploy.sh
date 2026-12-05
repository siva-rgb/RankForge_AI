#!/usr/bin/env bash
# Deploy (F0.9): install or upgrade the app release in one environment, from CI-built images.
#   bash deploy/deploy.sh local [<sha>]      default <sha>: git HEAD      (staging/prod: CD, task G1)
# CI's push-images job builds <IMAGES>/api:<sha> and <IMAGES>/web:<sha> on every push; this only deploys them.
# Helm runs the migrate hook Job first. If anything fails, --rollback-on-failure puts the previous
# release back, so a bad deploy never stays half-applied.
set -euo pipefail

ENV="${1:-}"
[ "$ENV" = local ] || { echo "usage: deploy.sh local [<sha>]   (staging/prod: task G1)" >&2; exit 2; }
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=deploy/env/local.env
. "$ROOT/deploy/env/$ENV.env"
ok()  { echo "ok   $*"; }
die() { echo "FAIL $*" >&2; exit 1; }
k() { kubectl --context "$KUBE_CONTEXT" -n "$NAMESPACE" "$@"; }
h() { helm --kube-context "$KUBE_CONTEXT" -n "$NAMESPACE" "$@"; }

SHA="${2:-$(git -C "$ROOT" rev-parse HEAD)}"
[[ "$SHA" =~ ^[0-9a-f]{40}$ ]] || die "<sha> must be a full 40-character commit id, got '$SHA'"

# 1. Locally, Tilt and CD must not share the namespace: Helm refuses to adopt objects Tilt created.
if ! h status "$RELEASE" >/dev/null 2>&1 && k get deployment api >/dev/null 2>&1; then
  die "the app in namespace $NAMESPACE was deployed by Tilt, not Helm: run 'tilt down', then deploy again"
fi

# ---- YOUR PART A ---------------------------------------------------------------------------
# 2. Both images for $SHA must exist before Helm touches anything (fail fast, clear reason).
#    For each of api and web:  docker manifest inspect "<IMAGES>/<name>:<SHA>"   (quiet: >/dev/null 2>&1)
#    If one is missing: die "image ... not found: has CI's push-images job finished for this commit?"
#    Then: ok "images for <first 7 characters of SHA> exist"      (hint: ${SHA:0:7})
# ---------------------------------------------------------------------------------------------
for name in api web; do
  docker manifest inspect "$IMAGES/$name:$SHA" >/dev/null 2>&1 \
    || die "image $IMAGES/$name:$SHA not found: has CI's push-images job finished for this commit?"
done
ok "images for ${SHA:0:7} exist"

# ---- YOUR PART B ---------------------------------------------------------------------------
# 3. helm upgrade --install, through the h function above:
#    - release "$RELEASE", chart "$ROOT/deploy/helm/app", values file "$ROOT/$VALUES" (-f)
#    - --set gitSha=$SHA  (the API's /version reports it)
#    - for api and web: --set <name>.image.repository=$IMAGES/<name>  and  --set <name>.image.tag=$SHA
#      (values-local.yaml points at Tilt's local images; these override it with CI's)
#    - --rollback-on-failure --timeout 5m
#    - if helm fails: die "helm upgrade failed; the previous release was restored (see: helm -n $NAMESPACE history $RELEASE)"
#    Then: ok "deployed ${SHA:0:7} to $ENV (revision <n>)"
#      the revision: h history "$RELEASE" --max 1 -o json, then pull out "revision" with grep -o / sed
# ---------------------------------------------------------------------------------------------
h upgrade --install "$RELEASE" "$ROOT/deploy/helm/app" -f "$ROOT/$VALUES" \
  --set gitSha="$SHA" \
  --set api.image.repository="$IMAGES/api" --set api.image.tag="$SHA" \
  --set web.image.repository="$IMAGES/web" --set web.image.tag="$SHA" \
  --rollback-on-failure --timeout 5m >/dev/null \
  || die "helm upgrade failed; the previous release was restored (see: helm -n $NAMESPACE history $RELEASE)"
rev="$(h history "$RELEASE" --max 1 -o json | grep -o '"revision":[0-9]*' | cut -d: -f2)"
ok "deployed ${SHA:0:7} to $ENV (revision $rev)"

echo "deploy.sh: ok ($ENV now runs ${SHA:0:7})"
