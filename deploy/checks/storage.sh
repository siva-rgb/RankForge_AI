#!/usr/bin/env bash
# Checks an environment's GCS buckets against the design: they exist, are in India, are private,
# use uniform access, are versioned where needed, have no public members, and keep deleted files
# recoverable for at least 7 days (soft delete).
#   bash deploy/checks/storage.sh dev            every dev bucket (F0.6b)
#   bash deploy/checks/storage.sh dev backups    only the buckets named (F0.5)
set -euo pipefail
ENV="${1:-}"; shift || true
case "$ENV" in dev) ;; *) echo "usage: storage.sh dev [bucket...]" >&2; exit 2;; esac
P="$(gcloud config get-value project 2>/dev/null || true)"
[ -n "$P" ] || { echo "storage.sh: no gcloud project set" >&2; exit 1; }
want=("$@"); [ ${#want[@]} -gt 0 ] || want=(assets corpus-restricted backups logs)

fail=0
ok()  { echo "ok   $*"; }
bad() { echo "FAIL $*" >&2; fail=1; }

for b in "${want[@]}"; do
  name="$P-$ENV-$b"
  # csv keeps empty fields (an unversioned bucket can show an empty versioning value)
  if ! row="$(gcloud storage buckets describe "gs://$name" \
      --format='csv[no-heading](location,public_access_prevention,uniform_bucket_level_access,versioning_enabled,soft_delete_policy.retentionDurationSeconds)' 2>/dev/null)"; then
    bad "$name: not found"; continue
  fi
  IFS=, read -r loc pap ubla ver soft <<<"$row"
  case "$b" in backups|corpus-restricted) want_ver=True;; *) want_ver=False;; esac
  if ! members="$(gcloud storage buckets get-iam-policy "gs://$name" --format='value(bindings.members)' 2>/dev/null)"; then
    bad "$name: cannot read its IAM policy"; continue
  fi

  # 1. Region
  if [ "$loc" = ASIA-SOUTH1 ]; then ok "$name: in India ($loc)"; else bad "$name: not in India (got $loc)"; fi

  # 2. Public access prevention
  if [[ "$pap" == "enforced" ]]; then
    ok "$name: public access prevented"
  else
    bad "$name: public access not prevented (got $pap)"
  fi
  # 3. Uniform bucket-level access
  if [[ "$ubla" == "True" ]]; then
    ok "$name: uniform access enabled"
  else
    bad "$name: uniform access not enabled (got $ubla)"
  fi

  # 4. Versioning
  if [[ "${ver:-False}" == "$want_ver" ]]; then
    ok "$name: versioning matches (got ${ver:-False}, want $want_ver)"
  else
    bad "$name: versioning mismatch (got ${ver:-False}, want $want_ver)"
  fi

  # 5. IAM public members
  case "$members" in
    *allUsers*|*allAuthenticatedUsers*)
      bad "$name: public IAM members found ($members)"
      ;;
    *)
      ok "$name: no public IAM members"
      ;;
  esac

  # 6. Soft delete: deleted files stay recoverable, even from a leaked writer key
  if [ "${soft:-0}" -ge 604800 ] 2>/dev/null; then
    ok "$name: soft delete keeps deleted files $(( soft / 86400 )) days"
  else
    bad "$name: soft delete under 7 days (got ${soft:-none}s)"
  fi
done

[ "$fail" = 0 ] && echo "storage.sh: ok ($ENV: ${want[*]})" || { echo "storage.sh: FAILED" >&2; exit 1; }
