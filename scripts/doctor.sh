#!/usr/bin/env bash
# RankForge developer doctor.
#   bash scripts/doctor.sh               check the toolchain against .tool-versions (minimum versions)
#   bash scripts/doctor.sh --clean-tree  fail if untracked/ignored files exist that Genesis would hash
# Works on Windows (Git Bash), macOS, Linux and CI. See docs/dev-setup.md.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$ROOT" || exit 2

fail=0
ok()   { printf '  ok    %s\n' "$*"; }
bad()  { printf '  FAIL  %s\n' "$*"; fail=1; }

is_windows() {
  case "$(uname -s 2>/dev/null)" in MINGW*|MSYS*|CYGWIN*) return 0 ;; esac
  [ "${OS:-}" = "Windows_NT" ]
}

# Normalise a path for comparison (Windows paths -> POSIX under Git Bash).
norm() {
  local p="$1"
  if is_windows && command -v cygpath >/dev/null 2>&1; then p="$(cygpath -u "$p" 2>/dev/null || echo "$p")"; fi
  printf '%s' "${p%/}"
}

inside_repo() {
  local p root
  p="$(norm "$1" | tr '[:upper:]' '[:lower:]')"
  root="$(norm "$ROOT" | tr '[:upper:]' '[:lower:]')"
  case "$p" in "$root"|"$root"/*) return 0 ;; esac
  return 1
}

# ---------------------------------------------------------------- clean tree
if [ "${1:-}" = "--clean-tree" ]; then
  # Directories Genesis does not hash, plus the source corpora (never committed).
  # Owner-private ignored notes listed explicitly.
  leftovers="$(git ls-files --others --directory --no-empty-directory 2>/dev/null | grep -Ev \
    '^\.genesis/|(^|/)(\.git|node_modules|\.venv|venv|dist|build|coverage|\.next|\.cache|__pycache__)(/|$)|^(data|corpus)/|^docs/gap_analysis\.md$|^project_spec\.md$' || true)"
  if [ -n "$leftovers" ]; then
    echo "clean-tree: untracked or ignored files would change the Genesis content hash:"
    printf '%s\n' "$leftovers" | sed 's/^/  /'
    echo "Move tool caches/state outside the repo (docs/dev-setup.md) or commit the files."
    exit 1
  fi
  echo "clean-tree: ok"
  exit 0
fi

# ---------------------------------------------------------------- toolchain
# version_ge A B  -> true if dotted version A >= B
version_ge() {
  local IFS=.
  local -a a b
  read -r -a a <<<"$1"; read -r -a b <<<"$2"
  for i in 0 1 2; do
    local x="${a[i]:-0}" y="${b[i]:-0}"
    x="${x//[!0-9]/}"; y="${y//[!0-9]/}"
    x="${x:-0}"; y="${y:-0}"
    if ((10#$x > 10#$y)); then return 0; fi
    if ((10#$x < 10#$y)); then return 1; fi
  done
  return 0
}

tool_version() {
  case "$1" in
    uv)        uv --version ;;
    python)    uv python find "$2" >/dev/null 2>&1 && uv run --no-project --python "$2" python --version ;;
    nodejs)    node --version ;;
    docker)    docker version --format '{{.Client.Version}}' ;;
    kubectl)   kubectl version --client ;;
    helm)      helm version --short ;;
    k3d)       k3d version ;;
    tilt)      tilt version ;;
    terraform) terraform version ;;
    k6)        k6 version ;;
    gitleaks)  gitleaks version ;;
    gh)        gh --version ;;
    *)         return 1 ;;
  esac 2>/dev/null | grep -Eo '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1
}

echo "Platform"
if is_windows; then
  if [ -n "${MSYSTEM:-}" ]; then ok "Git Bash ($MSYSTEM)"
  else bad "Windows detected but not running under Git Bash (MSYSTEM unset). WSL bash is not supported; run from Git Bash."; fi
else
  ok "$(uname -s)"
fi

echo "Tools (minimum versions from .tool-versions)"
while read -r name want _; do
  [ -z "${name:-}" ] && continue
  case "$name" in \#*) continue ;; esac
  have="$(tool_version "$name" "$want" || true)"
  if [ -z "$have" ]; then bad "$name: not found (need >= $want)"
  elif version_ge "$have" "$want"; then ok "$name $have"
  else bad "$name $have is older than $want"; fi
done < .tool-versions

if is_windows; then
  echo "Caches and tool state (must live outside the repo on Windows)"
  for var in RUFF_CACHE_DIR MYPY_CACHE_DIR TF_DATA_DIR; do
    val="${!var:-}"
    if [ "$var" = "TF_DATA_DIR" ] && [ -z "$val" ]; then
      ok "TF_DATA_DIR unset (Terraform gates set it per directory under \$TMPDIR)"; continue
    fi
    if [ -z "$val" ]; then bad "$var is not set (see docs/dev-setup.md)"
    elif inside_repo "$val"; then bad "$var=$val is inside the repo"
    else ok "$var=$val"; fi
  done
  ok "pytest cache disabled in gates (-p no:cacheprovider)"
fi

if [ "$fail" -ne 0 ]; then echo "doctor: FAILED (fix the items above; docs/dev-setup.md)"; exit 1; fi
echo "doctor: ok"
