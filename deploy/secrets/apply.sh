#!/usr/bin/env bash
# Decrypts every deploy/secrets/<env>/*.enc.yaml and applies it to the current cluster.
# The plain values only ever exist inside the pipe, never as a file on disk.
#   bash deploy/secrets/apply.sh local
set -euo pipefail

ENV="${1:-}"
[ -n "$ENV" ] || { echo "usage: apply.sh <env>" >&2; exit 2; }
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/$ENV"

# sops on Windows looks in %AppData% by default; point it at our key unless already set.
export SOPS_AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
[ -f "$SOPS_AGE_KEY_FILE" ] || { echo "apply.sh: age key not found at $SOPS_AGE_KEY_FILE" >&2; exit 1; }
case "$ENV" in local) CTX=k3d-rankforge;; *) echo "apply.sh: unknown env $ENV" >&2; exit 2;; esac

shopt -s nullglob                 # if nothing matches, the list is empty (not the literal pattern)
files=("$DIR"/*.enc.yaml)
[ ${#files[@]} -gt 0 ] || { echo "apply.sh: no secrets for $ENV"; exit 0; }


for f in "${files[@]}"; do
  # decrypt with sops, pipe into kubectl apply
  # echo the "applied" message, using basename
   sops -d "$f" | kubectl --context "$CTX" apply -f -
   echo "apply.sh: applied $(basename "$f")"
done