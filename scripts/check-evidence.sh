#!/usr/bin/env bash
# Validate an owner evidence note (docs/evidence/*.md).
#   bash scripts/check-evidence.sh docs/evidence/c-cloud.md
#   bash scripts/check-evidence.sh --self-test
# A note is a pointer, not the evidence itself. Required headings:
#   ## Decision            what was decided (one short paragraph)
#   ## Date                YYYY-MM-DD
#   ## Evidence location   where the real record lives (private store), e.g. "Owner drive: RankForge/legal/2027-01"
# Refused: emails, phone numbers, PAN, GSTIN, Aadhaar, IFSC, bank account numbers,
# and anything long enough to be pasted contract/legal text.
set -u

MAX_LINES=40

check() {
  local f="$1" errs=0
  err() { printf '  %s: %s\n' "$f" "$*"; errs=1; }

  if [ ! -s "$f" ]; then echo "  $f: missing or empty"; return 1; fi

  for h in 'Decision' 'Date' 'Evidence location'; do
    grep -Eq "^##[[:space:]]+$h[[:space:]]*$" "$f" || err "missing heading '## $h'"
  done

  # Date section must contain an ISO date.
  awk '/^##[[:space:]]+Date[[:space:]]*$/{f=1;next} /^##/{f=0} f' "$f" \
    | grep -Eq '(^|[^0-9])20[0-9]{2}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])([^0-9]|$)' \
    || err "'## Date' must contain a date as YYYY-MM-DD"

  # Each required section must have some content.
  for h in 'Decision' 'Evidence location'; do
    awk -v h="$h" '$0 ~ "^##[[:space:]]+" h "[[:space:]]*$" {f=1;next} /^##/{f=0} f && NF' "$f" | grep -q . \
      || err "'## $h' is empty"
  done

  local lines; lines="$(wc -l < "$f" | tr -d ' ')"
  [ "$lines" -le "$MAX_LINES" ] || err "$lines lines (max $MAX_LINES): notes are pointers, do not paste documents"

  # Sensitive data patterns (case-sensitive where the format is upper case).
  local -a names=(email phone PAN GSTIN Aadhaar IFSC bank-account)
  local -a pats=(
    '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
    '(\+91[ -]?)?[6-9][0-9]{4}[ -]?[0-9]{5}([^0-9]|$)'
    '(^|[^A-Z])[A-Z]{5}[0-9]{4}[A-Z]([^A-Z0-9]|$)'
    '[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]'
    '(^|[^0-9])[2-9][0-9]{3}[ -]?[0-9]{4}[ -]?[0-9]{4}([^0-9]|$)'
    '(^|[^A-Z])[A-Z]{4}0[A-Z0-9]{6}([^A-Z0-9]|$)'
    '(^|[^0-9-])[0-9]{9,18}([^0-9-]|$)'
  )
  for i in "${!pats[@]}"; do
    if grep -Eq "${pats[$i]}" "$f"; then err "looks like it contains ${names[$i]} data; keep it in the private store"; fi
  done
  if grep -Eiq 'whereas|hereinafter|indemnif|party of the first part|terms and conditions apply' "$f"; then
    err "looks like pasted legal text; link to it instead"
  fi

  return "$errs"
}

self_test() {
  _st_dir="$(mktemp -d "${TMPDIR:-/tmp}/rf-evidence.XXXXXX")" || exit 2
  trap 'rm -rf "$_st_dir"' EXIT; local dir="$_st_dir"
  local good="$dir/good.md" n=0 failed=0

  cat > "$good" <<'EOF'
# C-CLOUD evidence

## Decision
Staging and production on a provider with an India region; credits applied.

## Date
2026-12-05

## Evidence location
Owner drive: RankForge/cloud/2026-12 (account and billing records)
EOF
  # name|sed-expression applied to the good note; every one must be rejected
  local -a cases=(
    'no-decision|/^## Decision/d'
    'bad-date|s/2026-12-05/5 Dec 2026/'
    'empty-location|/^Owner drive/d'
    'email|s/credits applied/credits applied, contact a.b@example.com/'
    'phone|s/credits applied/call +91 98765 43210/'
    'pan|s/credits applied/PAN ABCDE1234F/'
    'gstin|s/credits applied/GSTIN 29ABCDE1234F1Z5/'
    'aadhaar|s/credits applied/id 2345 6789 0123/'
    'ifsc|s/credits applied/IFSC HDFC0001234/'
    'bank|s/credits applied/acct 123456789012/'
    'legal|s/credits applied/WHEREAS the parties agree/'
  )

  if check "$good" >/dev/null; then echo "  ok    valid note accepted"; else echo "  FAIL  valid note rejected"; check "$good"; failed=1; fi
  for c in "${cases[@]}"; do
    local name="${c%%|*}" expr="${c#*|}" f="$dir/${c%%|*}.md"
    sed "$expr" "$good" > "$f"
    n=$((n + 1))
    if check "$f" >/dev/null; then echo "  FAIL  $name accepted"; failed=1; else echo "  ok    $name rejected"; fi
  done
  { cat "$good"; for _ in $(seq 1 $MAX_LINES); do echo "filler"; done; } > "$dir/long.md"
  if check "$dir/long.md" >/dev/null; then echo "  FAIL  long note accepted"; failed=1; else echo "  ok    long note rejected"; fi
  check "$dir/missing.md" >/dev/null 2>&1 && { echo "  FAIL  missing file accepted"; failed=1; } || echo "  ok    missing file rejected"

  [ "$failed" -eq 0 ] && echo "check-evidence self-test: ok" || { echo "check-evidence self-test: FAILED"; exit 1; }
}

if [ "${1:-}" = "--self-test" ]; then self_test; exit 0; fi
if [ "$#" -eq 0 ]; then echo "usage: $0 <note.md>... | --self-test" >&2; exit 2; fi

status=0
for f in "$@"; do
  if check "$f"; then echo "ok: $f"; else status=1; fi
done
exit "$status"
