#!/usr/bin/env bash
# Assert that a GitHub Actions workflow run succeeded.
#   bash scripts/ci-green.sh <workflow-file> [--require-head] [--require-job NAME]...
#   --require-head      the run must be for the local HEAD commit, and HEAD must be pushed
#   --require-job NAME  a job whose name starts with NAME must have succeeded (matrix jobs included)
# Needs: gh (logged in), git.
set -euo pipefail

wf="${1:?usage: ci-green.sh <workflow-file> [--require-head] [--require-job NAME]...}"; shift
require_head=0; jobs=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --require-head) require_head=1 ;;
    --require-job) shift; jobs+=("${1:?--require-job needs a name}") ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

command -v gh >/dev/null || { echo "ci-green: gh not found" >&2; exit 1; }
sha="$(git rev-parse HEAD)"
branch="$(git rev-parse --abbrev-ref HEAD)"

if [ "$require_head" -eq 1 ]; then
  [ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "ci-green: uncommitted changes; CI cannot have tested this tree" >&2; exit 1; }
  git fetch -q origin "$branch" 2>/dev/null || true
  remote="$(git rev-parse -q --verify "origin/$branch" || true)"
  [ "$remote" = "$sha" ] || { echo "ci-green: HEAD $sha is not pushed to origin/$branch" >&2; exit 1; }
  filter=(--commit "$sha")
else
  filter=(--branch "$branch")
fi

run="$(gh run list --workflow "$wf" "${filter[@]}" --event push --limit 1 --json databaseId,status,conclusion,headSha \
  --jq '.[0] | select(.) | "\(.databaseId) \(.status) \(.conclusion) \(.headSha)"')"
[ -n "$run" ] || { echo "ci-green: no '$wf' push run found for ${filter[*]}" >&2; exit 1; }
read -r id status conclusion head <<<"$run"
echo "ci-green: run $id for ${head:0:7}: $status/$conclusion"
[ "$status" = "completed" ] || { echo "ci-green: run still $status; wait and retry (gh run watch $id)" >&2; exit 1; }
[ "$conclusion" = "success" ] || { echo "ci-green: run concluded $conclusion" >&2; exit 1; }

for j in "${jobs[@]}"; do
  n="$(gh run view "$id" --json jobs --jq "[.jobs[] | select(.name | startswith(\"$j\"))] | length")"
  bad="$(gh run view "$id" --json jobs --jq "[.jobs[] | select(.name | startswith(\"$j\")) | select(.conclusion != \"success\")] | length")"
  [ "$n" -gt 0 ] || { echo "ci-green: job '$j' did not run" >&2; exit 1; }
  [ "$bad" -eq 0 ] || { echo "ci-green: job '$j' did not succeed" >&2; exit 1; }
  echo "ci-green: job '$j' ok ($n)"
done
echo "ci-green: ok"
