#!/usr/bin/env bash
# Rebuild check (F0.3): proves the environment can be recreated from code alone.
#   bash deploy/checks/rebuild.sh ephemeral
# Creates a throwaway copy of the staging setup (env=ephemeral, own VPC/VM/IP, own state key),
# waits until k3s reports ready, then destroys it. Refuses any other environment.
# Needs: terraform, gcloud (logged in; ADC set), RANKFORGE_GCP_PROJECT or the active gcloud project.
# Cost: one spot e2-medium for ~10 minutes (a few rupees).
set -euo pipefail

[ "${1:-}" = "ephemeral" ] || { echo "rebuild.sh: only 'ephemeral' is allowed; staging and prod are never rebuilt by a check" >&2; exit 2; }

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
TF_ROOT="$ROOT/deploy/terraform/envs/staging"
PROJECT="${RANKFORGE_GCP_PROJECT:-$(gcloud config get-value project 2>/dev/null)}"
[ -n "$PROJECT" ] || { echo "rebuild.sh: set RANKFORGE_GCP_PROJECT or 'gcloud config set project <id>'" >&2; exit 1; }
BUCKET="${RANKFORGE_TF_STATE_BUCKET:-$PROJECT-tfstate}"

# All Terraform working state outside the repo, so the check leaves no files in the tree.
export TF_DATA_DIR="${TMPDIR:-/tmp}/rankforge-tf-ephemeral"
export TF_IN_AUTOMATION=1
tf() { terraform -chdir="$TF_ROOT" "$@"; }
vars=(-var "project_id=$PROJECT" -var "env=ephemeral")

tf init -input=false -reconfigure -backend-config="bucket=$BUCKET" -backend-config="prefix=envs/ephemeral" >/dev/null

cleanup() {
  echo "rebuild.sh: destroying ephemeral environment"
  for i in 1 2 3; do tf destroy -auto-approve -input=false "${vars[@]}" >/dev/null && return 0; sleep 15; done
  echo "rebuild.sh: DESTROY FAILED; delete rankforge-ephemeral-* resources in project $PROJECT by hand" >&2
  return 1
}
trap 'cleanup || exit 1' EXIT

echo "rebuild.sh: creating ephemeral environment in $PROJECT"
tf apply -auto-approve -input=false "${vars[@]}" >/dev/null
name="$(tf output -raw instance_name)"; zone="$(tf output -raw zone)"

echo "rebuild.sh: waiting for k3s on $name"
for i in $(seq 1 60); do
  ready="$(gcloud compute instances get-guest-attributes "$name" --zone "$zone" --project "$PROJECT" \
    --query-path=rankforge/k3s-ready --format='value(value)' 2>/dev/null || true)"
  if [ "$ready" = "true" ]; then echo "rebuild.sh: ok (k3s ready on a freshly built environment)"; exit 0; fi
  sleep 10
done
echo "rebuild.sh: k3s did not become ready within 10 minutes" >&2
exit 1
