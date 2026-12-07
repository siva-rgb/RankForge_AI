#!/usr/bin/env bash
# Rollback test (F0.9): a bad release can be undone with one command, and the site serves the good
# version again.
#   bash deploy/checks/rollback.sh local        (staging/prod: task G1)
#   1. deploy GOOD (git HEAD) and smoke-check it; remember its Helm revision
#   2. deploy BAD as the pretend bad release; smoke-check that it is live. BAD is the newest earlier
#      commit (up to 10 back) that has CI-built images and the same migrations as GOOD: an older image
#      cannot run its migrate hook against a newer schema (Alembic refuses an unknown revision).
#   3. helm rollback to GOOD's revision, timed
#   4. smoke-check that GOOD serves again, and Helm's history says "Rollback to <revision>"
# Rollback does not run the migrate hook (it is pre-install/pre-upgrade only): the schema stays at
# its newest version, so every migration must keep the previous app version working (expand/contract).
# GOOD needs CI-built images. Whatever happens, the cluster ends on GOOD.
set -euo pipefail

ENV="${1:-}"
[ "$ENV" = local ] || { echo "usage: rollback.sh local   (staging/prod: task G1)" >&2; exit 2; }
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=deploy/env/local.env
. "$ROOT/deploy/env/$ENV.env"
ok()  { echo "ok   $*"; }
die() { echo "FAIL $*" >&2; exit 1; }
h() { helm --kube-context "$KUBE_CONTEXT" -n "$NAMESPACE" "$@"; }
rev() {   # latest Helm revision
  local r; r="$(h history "$RELEASE" --max 1 -o json | grep -o '"revision":[0-9]*' | cut -d: -f2)" || true
  [[ "$r" =~ ^[0-9]+$ ]] || die "cannot read the Helm revision (helm -n $NAMESPACE history $RELEASE)"
  echo "$r"
}
deploy() { bash "$ROOT/deploy/deploy.sh" "$ENV" "$1" >/dev/null || die "deploy of ${1:0:7} failed"; }
smoke()  { EXPECT_SHA="$1" bash "$ROOT/deploy/checks/smoke.sh" "$ENV" >/dev/null || die "smoke check for ${1:0:7} failed"; }

GOOD="$(git -C "$ROOT" rev-parse HEAD)"
has_images() { docker manifest inspect "$IMAGES/api:$1" >/dev/null 2>&1 && docker manifest inspect "$IMAGES/web:$1" >/dev/null 2>&1; }
BAD=""
for c in $(git -C "$ROOT" rev-list --max-count=10 "$GOOD~1"); do
  git -C "$ROOT" diff --quiet "$c" "$GOOD" -- apps/api/migrations || continue   # schema differs: cannot go back by deploy
  has_images "$c" && { BAD="$c"; break; }
done
[ -n "$BAD" ] || die "no earlier commit (10 back) has CI-built images and GOOD's migrations: push a commit, wait for CI, run again"

# If the test stops half-way (e.g. on BAD), put GOOD back so the cluster is never left on the old version.
done=0
restore() {
  [ "$done" = 1 ] && return 0
  echo "rollback.sh: test stopped; redeploying ${GOOD:0:7}" >&2
  if bash "$ROOT/deploy/deploy.sh" "$ENV" "$GOOD" >/dev/null 2>&1      && EXPECT_SHA="$GOOD" bash "$ROOT/deploy/checks/smoke.sh" "$ENV" >/dev/null 2>&1; then
    echo "rollback.sh: ${GOOD:0:7} restored and smoke-checked" >&2
  else
    echo "rollback.sh: restoring ${GOOD:0:7} failed too; run deploy/deploy.sh $ENV and deploy/checks/smoke.sh $ENV" >&2
  fi
}
trap restore EXIT

# ---- YOUR PART A ---------------------------------------------------------------------------
# Steps 1 and 2, with the deploy, smoke and rev helpers above.
#   - deploy "$GOOD"; smoke "$GOOD"; good_rev="$(rev)"
#     ok "GOOD ${GOOD:0:7} live (revision $good_rev)"
#   - deploy "$BAD"; smoke "$BAD"
#     ok "BAD ${BAD:0:7} live (revision <rev>): the pretend bad release"
# ---------------------------------------------------------------------------------------------
deploy "$GOOD"
smoke "$GOOD"
good_rev="$(rev)"
ok "GOOD ${GOOD:0:7} live (revision $good_rev)"
deploy "$BAD"
smoke "$BAD"
bad_rev="$(rev)"
ok "BAD ${BAD:0:7} live (revision $bad_rev): the pretend bad release"


# ---- YOUR PART B ---------------------------------------------------------------------------
# Steps 3 and 4.
#   - t0=$(date +%s); then: h rollback "$RELEASE" "$good_rev" --wait --timeout 5m >/dev/null || die "helm rollback failed"
#     took=$(( $(date +%s) - t0 ))
#   - smoke "$GOOD"
#   - Helm's newest history entry must describe the rollback:
#       h history "$RELEASE" --max 1 -o json | grep -q "\"description\":\"Rollback to $good_rev\"" || die "..."
#   - ok "rolled back to ${GOOD:0:7} in ${took}s (revision <rev>, 'Rollback to $good_rev')"
#   - done=1   (so the EXIT trap doesn't redeploy)
# ---------------------------------------------------------------------------------------------
t0=$(date +%s)
h rollback "$RELEASE" "$good_rev" --wait --timeout 5m >/dev/null || die "helm rollback to revision $good_rev failed"
took=$(( $(date +%s) - t0 ))
smoke "$GOOD"
h history "$RELEASE" --max 1 -o json | grep -q "\"description\":\"Rollback to $good_rev\"" \
  || die "Helm's newest revision is not 'Rollback to $good_rev' (see: helm -n $NAMESPACE history $RELEASE)"
new_rev="$(rev)"
ok "rolled back to ${GOOD:0:7} in ${took}s (revision $new_rev, 'Rollback to $good_rev')"
done=1


echo "rollback.sh: ok (bad release ${BAD:0:7} rolled back; ${GOOD:0:7} serving)"
