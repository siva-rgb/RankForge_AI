# Developer setup

Minimum tool versions are pinned in [.tool-versions](../.tool-versions). Check your machine with:

```bash
bash scripts/doctor.sh             # toolchain, shell and cache locations
bash scripts/doctor.sh --clean-tree  # no stray files that would make Genesis proofs stale
```

## Windows (Git Bash only)

Run every repo command, including `genesis`, from **Git Bash**. Under PowerShell, `bash` can resolve to the WSL launcher, and gates then fail. `doctor.sh` refuses to pass on Windows unless `$MSYSTEM` is set.

Install the tools from PowerShell:

```powershell
winget install astral-sh.uv OpenJS.NodeJS.LTS Helm.Helm k3d.k3d Hashicorp.Terraform GrafanaLabs.k6 Gitleaks.Gitleaks GitHub.cli
# Tilt has no winget package:
iex ((New-Object net.webclient).DownloadString('https://raw.githubusercontent.com/tilt-dev/tilt/master/scripts/install.ps1'))
```

Docker Desktop and kubectl are also required. Then, in Git Bash:

```bash
uv python install 3.12
```

### Keep caches outside the repo

Genesis hashes every file in the working tree, so a cache file written inside the repo makes earlier gate proofs stale. Add these lines to `~/.bashrc`:

```bash
export RUFF_CACHE_DIR="$HOME/.cache/rankforge/ruff"
export MYPY_CACHE_DIR="$HOME/.cache/rankforge/mypy"
```

- Pytest gates run with `-p no:cacheprovider`.
- Terraform gates set `TF_DATA_DIR` under `$TMPDIR` themselves.

Restart Git Bash after editing `~/.bashrc` or installing tools, so the new `PATH` is picked up.

## macOS / Linux / CI

Install the same tools with your package manager (`brew install uv node helm k3d tilt-dev/tap/tilt terraform k6 gitleaks gh`). The Git Bash and cache-location checks apply only on Windows.

## Owner evidence notes

Owner tasks (C-*) are closed with a short note in `docs/evidence/<task>.md`. The note has three headings:

- `## Decision`
- `## Date` (YYYY-MM-DD)
- `## Evidence location`

The note is a pointer only. Keep contacts, KYC, PAN/GSTIN, bank details and legal text in your private store. Check a note with:

```bash
bash scripts/check-evidence.sh docs/evidence/c-cloud.md
```
