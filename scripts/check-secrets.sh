#!/usr/bin/env bash
# Every tracked file under deploy/secrets/ must be a SOPS-encrypted *.enc.yaml (F0.7).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
bad=0
while IFS= read -r f; do
  case "$f" in *.enc.yaml) ;; *.sh) continue;; *) echo "check-secrets: not *.enc.yaml: $f"; bad=1; continue;; esac
  grep -q '^sops:' "$f" && grep -q '^    mac: ENC\[' "$f" \
    || { echo "check-secrets: not SOPS-encrypted: $f"; bad=1; }
done < <(git ls-files deploy/secrets)
[ "$bad" -eq 0 ] && echo "check-secrets: ok"
exit "$bad"