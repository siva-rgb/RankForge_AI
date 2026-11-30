#!/usr/bin/env bash
# Decrypts every deploy/secrets/<env>/*.enc.yaml and applies it to the current cluster.
# The plain values only ever exist inside the pipe, never as a file on disk.
#   bash deploy/secrets/apply.sh local
set -euo pipefail

ENV="${1:-}"
[ -n "$ENV" ] || { echo "usage: apply.sh <env>" >&2; exit 2; }
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/$ENV"

shopt -s nullglob                 # if nothing matches, the list is empty (not the literal pattern)
files=("$DIR"/*.enc.yaml)
[ ${#files[@]} -gt 0 ] || { echo "apply.sh: no secrets for $ENV"; exit 0; }

# YOUR PART: loop over "${files[@]}". For each file:
#   1. decrypt it with sops and pipe the result into: kubectl apply -f -
#   2. print: apply.sh: applied <file name>     (hint: basename "$f")

for f in "${files[@]}"; do
  # decrypt with sops, pipe into kubectl apply
  # echo the "applied" message, using basename
   sops -d "$f" | kubectl apply -f -
   echo "apply.sh: applied $(basename "$f")"
done