# RankForge AI — Build Log

A plain-language journal of every step taken on RankForge AI so far: what was done, why it was needed, and what it produced.

**How to read it**
- **Phase A** covers design and planning. No product code was written in this phase.
- **Phase B** covers building, one task at a time. Each command shows the shell to use, why it was run, and what success looks like.
- Short commit IDs (like `c6a7aae`) point to saved versions in git. Run `git show <id>` to see one.
- Unfamiliar words are explained in the [Glossary](#glossary) at the end.

Approver for all decisions: **Sivananda** (project owner).

---

## Phase A: Design and planning

### A1. Understanding the project and finding the gaps

| | |
|---|---|
| **What was done** | Read every design document (`project_spec.md`, BRD, HLD, TDD, DATA_SOURCES, FINETUNING_RESEARCH) and checked the `data/` folder and git history. Wrote a critical review of the plan: gaps, risks, "known unknowns" (questions we know we can't answer yet) and "unknown knowns" (things already available that the plan wasn't using). |
| **Why** | Before building, we needed one shared, honest picture of what RankForge is and where the plan was weak. The main finding: the engineering was strong, but the business side was unproven, and subject-expert (SME) review time was the real bottleneck, not computing cost. |
| **Result** | The review. Your annotated notes on it later became `docs/gap_analysis.md` (see A3). |

### A2. "Does it still work if I swap JEE for a Railways exam?"

| | |
|---|---|
| **What was done** | Compared JEE Main with RRB NTPC / Group D: paper shape, time per question, marking, language, which questions code can check, and how quickly content goes out of date. |
| **Why** | You want RankForge to serve many exams, not just JEE. We had to know which parts of the design were truly exam-neutral. |
| **Result** | The answer: the **platform** carries over, the **question-making workflow** only about half carries over, and some JEE-specific assumptions were built into the logic. This led to the "multi-exam standard": 12 named extension points (X-1 to X-12) that each exam fills in, so a new exam adds configuration and plug-ins instead of changing the core. |

### A3. Restructuring the gap analysis into an architect's brief

| | |
|---|---|
| **What was done** | Rewrote your annotated `docs/gap_analysis.md` into a brief another AI "architect" could act on. It contains fixed decisions (D-1 to D-10), the multi-exam standard, a register of numbered gaps (G-01 onward) with priorities, risks, open questions and a "definition of done". |
| **Why** | Your notes (SMEs from your own contacts, low per-exam price, 2 engineers, production-grade infrastructure built one feature at a time, cloud-agnostic, JEE Main first) had to become firm rules the architect could not reopen. |
| **Result** | `docs/gap_analysis.md` v1.0. Note: this file is listed in `.gitignore`, so it is on your disk but **not in git**. Your original copy was backed up first. |

### A4. Your two clarifications

| Clarification | What it means in the design |
|---|---|
| **₹50 is a placeholder price.** It buys access to attempt an exam's tests, and may change before launch. | Price is a setting in each exam's configuration, never a number written into code. The cost model shows break-even at ₹30, ₹50 and ₹99. |
| **Elo first, then IRT, then BKT.** All three are used. | Recorded as decision D-10. Elo (the chess-style rating) works from day one with little data. IRT (rates question difficulty and student ability on one scale) takes over once there are enough answers. BKT (tracks whether a student has mastered each concept) follows. All three sit behind one interface, so switching never changes the test engine. Each switch happens only when the new model predicts better, and can be undone with one setting. |

### A5. The architect pass

| | |
|---|---|
| **What was done** | Three AI workers updated the design documents in parallel, all using one shared list of names so they agreed. Then their results were cross-checked and leftover mismatches fixed. |
| **Why** | The design documents had to reflect the multi-exam standard, staged learner model, per-exam pricing and feature-by-feature delivery before any planning could start. |
| **Result** | BRD v0.3, HLD v0.2, TDD v0.3, DATA_SOURCES v0.2, FINETUNING_RESEARCH v0.2, and five new decision records (ADRs) in `docs/adr/`: |

| ADR | Decision |
|---|---|
| 0010 | Extension points and subject families (how any exam plugs in) |
| 0011 | Verifier registry and blind solver (answers checked by code, then by a second AI that doesn't see the answer) |
| 0012 | Staged learner model (Elo → IRT → BKT) |
| 0013 | Vertical-slice delivery (build one feature all the way to production, then the next) |
| 0014 | Price as per-exam configuration |

`data/` and `corpus/` were also added to `.gitignore`, so the copyrighted PDFs can't be committed by accident. You committed this work on `main` as `941a1d5`.

### A6. Roadmap verification

| | |
|---|---|
| **What was done** | Checked the roadmap dates across the BRD, HLD and TDD, and tested the plan against its own numbers. |
| **Why** | Dates agreed, but the logic didn't. For example, a "full JEE mock" was promised before Chemistry and Maths content existed, and content was treated as one stage when it is really continuous work limited by review time. |
| **Result** | The roadmap was restructured into three tracks (A: build, B: content and review, C: owner and business work), with a sectional mock first and the full mock later, a buffer before launch, and owner lead times. This became `docs/ROADMAP.md` v0.2. |

### A7. Alignment check: "Is everything lined up? Can I start building?"

| | |
|---|---|
| **What was done** | Checked that slice names and dates match in every document, and that every requirement, component and extension point maps to a roadmap feature. Fixed two stale lines (beta dates in ADR-0013, risk #1 in the closure report). |
| **Why** | Building on misaligned documents means rework later. |
| **Result** | Design aligned. One blocker remained: Genesis (our project tool) does not allow code until a specification and plan are approved. |

### A8. SPEC.md drafted and approved

| | |
|---|---|
| **What was done** | Wrote `SPEC.md` for **Release 1, the JEE Main public launch**: 33 functional requirements, 11 non-functional requirements and 17 testable acceptance criteria, plus constraints, non-goals, risks and open questions Q-1 to Q-12. Each requirement points back to its source in the BRD, TDD or ROADMAP. |
| **Why** | Genesis needs an approved spec before planning. It is the contract the plan and every check are measured against. |
| **Result** | `genesis spec check` passed (61 requirements). Approved by Sivananda ("Release 1 spec reviewed"). Committed on the new branch `docs/design-baseline` as `b9a5c18`, together with ROADMAP v0.2 and the Genesis project state. |

### A9. Removing `msg.txt` and setting the Genesis objective

| | |
|---|---|
| **What was done** | Deleted `msg.txt` (a stray commit-message file committed by accident) and wrote the project's one-sentence objective into Genesis. |
| **Why** | Keep the repo clean, and give every future session the same statement of what we are building. |
| **Result** | Commit `d9e1730`. The objective: *build a low-cost, multi-exam AI exam-prep platform whose questions are computationally verified and independently cross-checked, with misconception-specific feedback and adaptive practice; Release 1 is the JEE Main public launch (Oct 2027), and further exams are added through Exam Packs and plug-ins with no core changes.* |

### A10. The task plan, reviews, fixes and approval

| | |
|---|---|
| **What was done** | Created the task plan and ran `genesis plan check`. A first version had 17 tasks. After your pasted reviews, two independent AI review rounds and my own checks, it was rebuilt to **38 tasks**. |
| **Why** | Genesis's own check only confirms every requirement has a task. The reviews tested what it doesn't: the order tasks run in, whether each check can really run on Windows, and whether proofs would go stale. |
| **Result** | Plan approved by Sivananda on 2026-11-28 ("S0+S1 detailed; S2-L blocked placeholders, re-planned at slice start"). Committed as `dd3ab12`. |

Examples of issues the reviews caught and fixed:

| Issue | Fix |
|---|---|
| A slice depended on a task that didn't exist | Pointed it to the right task (F1.6) |
| Under PowerShell, `bash` starts WSL and checks fail | Genesis must be run from Git Bash on Windows; `doctor.sh` checks this |
| Cache files inside the repo would make proofs stale | Caches moved outside the repo; a "clean-tree" check added |
| Type check would fail on an empty folder | Added a small starter file |
| Owner tasks used a checker no task had built yet | All of them now depend on F0.0 |
| S6 (payments) unlocked mocks that only S5 builds | S6 now depends on S5 |

What the 38 tasks are:

| Group | Count | Status |
|---|---|---|
| S0 Foundation (F0.0–F0.9) | 10 | Detailed, ready to build |
| S1 Exam setup (F1.1–F1.6) | 6 | Detailed, ready to build |
| Owner tasks (C-CLOUD, C-LEGAL, C-SME-PHY …) | 14 | Closed by you with a short evidence note and sign-off |
| S2–S7, the NTA pattern re-check (FL.5), and launch hardening (L) | 8 | Locked placeholders, planned in detail when each stage starts |

### A11. Explanations given along the way

| Question | Short answer |
|---|---|
| **What am I approving?** | The first two stages in detail: the technical foundation (S0) and the exam setup (S1). Everything else is listed but locked. |
| **Does the plan cover the whole project?** | It covers all of Release 1 (the JEE Main launch). Post-launch operations (Nov 2027 – Apr 2028), growing the pool to about 13.8k questions, and Release 2+ (NEET, JEE Advanced, Hindi, Android, Railways/Banking, fine-tuning) are not in it. Each will get its own spec and plan later. |
| **How does a question reach a student?** | Questions are **not** made when a student arrives. They are made in advance, checked by code and AI, approved by an SME, and stored in a **question pool**. Students are served from the pool: two new students may see the same questions, and a returning student sees ones they haven't seen. When a topic runs low, a background job orders more. The pool *is* the cache. This keeps quality checked, answers instant and AI cost per student near zero. |
| **Where do the AI agent pipeline and fine-tuning sit?** | Knowledge loading, the agent pipeline and the SME review console are stage **S2** (Physics, Feb–Apr 2027). Automatic pool refill plus Chemistry and Maths are **S4** (May–Jun 2027). Fine-tuning is **Release 2** (roadmap items **R2.3 and R2.4**, 2028 onward) and is a non-goal for Release 1. Release 1 only collects the data that makes fine-tuning possible later. |

---

## Phase B: Build, slice S0

### Task F0.0 — Developer toolchain

**Goal:** make sure every tool the project needs is installed at the right version, so later checks can run on your laptop.

**Done when:** two checks (gates) pass: `doctor` (all tools present) and `evidence-checker` (the owner-note checker passes its own self-test).

#### (a) Scripts written

| | |
|---|---|
| **Who** | Claude |
| **What** | Four files, committed as `54ae933`. |
| **Why** | We needed one command that tells you what is missing, and a checker for your owner-task notes. |

| File | What it does |
|---|---|
| `scripts/doctor.sh` | Checks each tool is installed at the minimum version, that you're in Git Bash on Windows, and that caches live outside the repo. With `--clean-tree` it also flags stray files that would make Genesis proofs stale. |
| `scripts/check-evidence.sh` | Checks an owner note in `docs/evidence/`. It needs three headings (Decision, Date, Evidence location) and refuses emails, phone numbers, PAN, GSTIN, Aadhaar, IFSC, bank numbers and pasted legal text. |
| `.tool-versions` | Minimum version of each tool (e.g. Python 3.12, Node 22, Helm 3.14). |
| `docs/dev-setup.md` | Install steps for each tool. |

The first doctor run failed as expected: uv, Python 3.12, Helm, k3d, Tilt, Terraform, k6, Gitleaks and `gh` were missing, and Node was too old.

#### (b) Install the tools with winget

**Shell:** PowerShell

```powershell
winget install astral-sh.uv OpenJS.NodeJS.LTS Helm.Helm k3d.k3d Hashicorp.Terraform GrafanaLabs.k6 Gitleaks.Gitleaks GitHub.cli
```

- **Why:** installs eight tools in one go. You ran it yourself because installers can ask for admin rights.
- **What happened:** 7 of 8 installed. The GitHub CLI failed with **exit code 1602**, which means "installation cancelled". This usually happens when the Windows "Allow this app to make changes?" pop-up is closed or answered No.

| Tool | Installed version | Used for |
|---|---|---|
| uv | 0.13.10 | Python and package manager |
| Node.js | 26.13.1 | The website (Next.js) |
| Helm | 4.3.2 | Installing apps on Kubernetes |
| k3d | 5.9.0 | A small Kubernetes cluster on your laptop |
| Terraform | 1.17.2 | Creating cloud servers from code |
| k6 | 2.4.0 | Load testing |
| Gitleaks | 8.30.1 | Catching passwords committed by mistake |
| GitHub CLI | cancelled | Talking to GitHub from the terminal |

- **Success looks like:** winget reports "Successfully installed" for each package.

#### (c) Retry the GitHub CLI and install Tilt

**Shell:** PowerShell

```powershell
winget install GitHub.cli
```
- **Why:** the first attempt was cancelled. Click **Yes** on the admin pop-up (it can hide behind other windows; check the taskbar).

```powershell
iex ((New-Object net.webclient).DownloadString('https://raw.githubusercontent.com/tilt-dev/tilt/master/scripts/install.ps1'))
```
- **Why:** Tilt (runs the whole app on your laptop and reloads it as code changes) is not on winget, so it uses its own install script.
- **Success looks like:** both finish without errors. `gh` ended up in `C:\Program Files\GitHub CLI`.

#### (d) Keep tool caches outside the repo

**Shell:** Git Bash

```bash
echo 'export RUFF_CACHE_DIR="$HOME/.cache/rankforge/ruff"' >> ~/.bashrc
echo 'export MYPY_CACHE_DIR="$HOME/.cache/rankforge/mypy"' >> ~/.bashrc
source ~/.bashrc
```

- **Why:** Genesis proves a task is done by recording a fingerprint (hash) of **every file in the repo**. Ruff and mypy (the code checkers) normally write cache files inside the repo. Those files would change the fingerprint and make earlier proofs look out of date ("stale"). These lines tell both tools to keep their caches in your home folder instead.
- **Success looks like:** doctor shows `ok RUFF_CACHE_DIR=...` and `ok MYPY_CACHE_DIR=...`.

#### (e) Doctor still said "not found": stale PATH

- **What happened:** doctor still showed `FAIL ... not found` for uv, Python, Helm, k3d, Terraform, k6, Gitleaks and `gh`, even though they were installed.
- **Why:** PATH (the list of folders Windows searches for programs) was updated by the installers, but your Git Bash was opened inside VS Code. It keeps the PATH VS Code had when it started, before the installs. A new terminal tab is not enough.
- **Fix:** close **every** VS Code window, then reopen it.
- **Check (Git Bash):**
  ```bash
  which uv helm k3d terraform k6 gitleaks gh
  ```
  **Success looks like:** each tool prints a folder path.

#### (f) Install Python 3.12

**Shell:** Git Bash

```bash
uv python install 3.12
```

- **Why:** the spec requires Python 3.12. The Python already on the laptop was 3.11 from the Microsoft Store. This step had failed earlier only because `uv` wasn't on PATH yet.
- **Success looks like:** uv reports Python 3.12 installed (doctor later showed 3.12.16).

#### (g) Run the doctor

**Shell:** Git Bash, in the project folder

```bash
cd "/c/Users/Asus/OneDrive/Desktop/Data Analytics/Project/RankForge_AI"
bash scripts/doctor.sh
```

- **Why:** confirms every tool, the shell and the cache settings in one go.
- **Success looks like:** every line says `ok` and the last line is `doctor: ok`. That is what you got.

#### (h) Record the proof and close F0.0

**Shell:** Git Bash, in the project folder

```bash
genesis gate . F0.0
genesis task complete . --id F0.0
```

- **Why:** `genesis gate` runs F0.0's two checks and saves the results as evidence. `genesis task complete` marks the task done, which only works if that evidence is fresh.
- **Success looks like:** both `doctor` and `evidence-checker` pass, and F0.0 shows as done.
- **Result:** the evidence files (`.genesis/evidence/F0.0-doctor.json`, `F0.0-evidence-checker.json`) were committed as `c6a7aae`.

#### (i) Log in to the GitHub CLI

**Shell:** Git Bash

```bash
gh auth login
gh auth status
```

Choose **GitHub.com → HTTPS → Login with a web browser**, then enter the code it shows.

- **Success looks like:** `gh auth status` says you are logged in to github.com.

**Why do we need this when we already use `git commit`?** They do different jobs:

| | `git commit` / `git push` | `gh` (GitHub CLI) |
|---|---|---|
| What it does | Saves code on your computer (commit) and uploads it to GitHub (push) | Lets the terminal ask GitHub questions and give it instructions |
| Talks to | Your local repo; push sends files to GitHub | GitHub website features: Actions, pull requests, secrets |
| Example | "Save this version" | "Did the automatic tests pass on GitHub for my latest commit?" |

In F0.1 we set up **GitHub Actions**, the automatic checks GitHub runs every time you push. One of F0.1's gates (`ci-green`) must confirm that GitHub's run **passed for this exact commit**. That result lives on GitHub, not in your git history, and `gh` is how a script reads it. Later stages also use `gh` to open pull requests, store deployment secrets in GitHub (never in code), and check that a deploy went out. You only log in once.

**F0.0 status: done.**

---

## Up next

**F0.1 — Code skeleton and CI (in progress).** It creates:
- a FastAPI backend and a Next.js frontend, each with one smoke test;
- code-quality checks (ruff, mypy, eslint, TypeScript);
- two Docker images;
- the GitHub Actions pipeline.

Its gates include the checks above, both image builds, the `ci-green` check, and the clean-tree check. When it's ready, you'll get the exact commands to push and run the gates.

## Phase B continued

<!-- Later entries are appended below this line. -->

### F0.1: Code skeleton and CI (2026-11-28)

**Goal:** an empty but real app that builds, passes its checks and is built by GitHub on every push. Every later feature is added to this skeleton.

**What Claude built:**

| Part | Files | Why |
|---|---|---|
| Backend (API) | `apps/api/rankforge_api/main.py`: `/healthz` and `/version` | `/healthz` lets Kubernetes check the app is alive. `/version` reports the commit it was built from, so later deploy checks can prove the right version is live. |
| Frontend (web) | `apps/web/`: Next.js page "RankForge AI, coming soon" | The student app grows from here. |
| Python setup | `pyproject.toml`, `uv.lock` | Lists the libraries with exact locked versions, so every machine and CI installs the same thing. |
| Checks | ruff (style), mypy (types), pytest (2 smoke tests); eslint and tsc for web | Catch mistakes automatically before code ships. |
| Containers | `apps/api/Dockerfile`, `apps/web/Dockerfile` | Packages each app the same way for staging and production. |
| Safety | `.dockerignore` keeps `data/`, `corpus/`, docs and secrets out of images; `.gitignore` now skips `node_modules`, `.next`, `.venv` and caches | Copyrighted source material must never end up in an image, and build junk must never end up in git. |
| Line endings | `.gitattributes` (`eol=lf`) | Windows would otherwise convert scripts to CRLF line endings, which breaks bash. |
| CI | `.github/workflows/ci.yml`: python, web and secrets-scan jobs, then push-images | On every push, GitHub re-runs all checks on a clean machine, scans for leaked secrets, and stores both images in GitHub's registry (ghcr.io). |
| CI proof | `scripts/ci-green.sh` | Asks GitHub (through `gh`) whether CI passed for **this exact commit**. This is why `gh auth login` was needed. |

**Checked locally:**
- ruff, mypy and 2 smoke tests pass;
- web lint, typecheck and build pass;
- both images build, and running them returned `{"status":"ok"}` and the web page.

**Found during the work:**
- The first `git add` picked up `node_modules`, because `.gitignore` didn't list it yet. It was unstaged and the ignore list fixed.
- gitleaks (the secret scanner) flags two lines of `docs/HLD.md`, in the tech-stack table, as a "generic API key". They are false positives (plain text, no key). The owner must decide how to handle them, because the CI secret scan fails until they do. Claude is not allowed to allow-list scanner findings by itself.

**What the owner ran (Git Bash):**

| Step | Command | Why | Result |
|---|---|---|---|
| 1 | `gitleaks git --no-banner --redact -v . \| grep -E "File\|Line\|Fingerprint"` | Look at the two flagged lines before silencing anything | Confirmed false positives |
| 2 | Wrote the two fingerprints to `.gitleaksignore` and committed | Allow-list exactly those two findings, nothing else | Commit `117dbe7` |
| 3 | `git push -u origin docs/design-baseline` | Send the code to GitHub so CI runs on a clean machine | Branch on GitHub |
| 4 | `gh run watch` | Watch CI | Said "no in progress runs": CI had already **finished**, green in 2m34s. All 5 jobs passed: python, web, secrets-scan, push-images (api), push-images (web) |
| 5 | `genesis gate . F0.1 --timeout 1800000` | Run all 12 F0.1 checks and record proof | All 12 passed |

**Tip:** `gh run watch` only shows runs that are still going. Use `gh run list` to see finished ones.

6. The owner ran `genesis task complete . --id F0.1`, and Claude committed the proof and this log (`8fc5ea9`).

### F0.2: Local Kubernetes cluster (2026-11-28)

**Goal:** run the app on the laptop the same way it will run in production. Problems then show up locally, not first in staging.

**What Claude built:**

| Part | File | What it is, simply | Why |
|---|---|---|---|
| Local cluster | `deploy/local/k3d.yaml` | A small Kubernetes cluster inside Docker (k3d), plus a private image store on port 5005 | Production runs on Kubernetes, so local runs on Kubernetes too |
| Helm chart | `deploy/helm/app/` | The install recipe for the app: 2 deployments (api, web), 2 services, 1 ingress (front door) | **The same recipe** is used for local, staging and production. Only the values file changes |
| Values | `values.yaml` (production-shaped defaults), `values-local.yaml` (1 copy each, small memory) | Settings per environment | Heavy parts (Postgres, Valkey, workers, sandbox, embedder) have on/off switches, off for now, so a 16 GB laptop can run a subset |
| Tilt | `Tiltfile` | Watches your code, rebuilds the images and redeploys automatically | A fast edit → see-it-running loop |
| Start script | `deploy/local/up.sh` | `up.sh` starts the dev loop; `--ci` builds, deploys, waits until healthy, checks it through the front door, and exits; `--down` deletes the cluster | One command for everything, and the `--ci` mode is the F0.2 gate |

**Safety built in:**
- Containers run as a non-root user with no extra Linux privileges.
- Each container has health checks (readiness and liveness) and memory limits.

**Problem found and fixed:** on Windows, k3d first set the cluster's API address to the laptop's Wi-Fi IP (192.168.x.x), so `kubectl` timed out. Fixed by pinning the API to `127.0.0.1` in `k3d.yaml`.

**Result:** `bash deploy/local/up.sh --ci` printed "SUCCESS. All workloads are healthy" and `up.sh: ok`. The API and the web page respond at `http://rankforge.localhost:8080`. The first run takes about 5 minutes (downloads and first builds); later runs are much faster.

The owner ran the F0.2 gates and `genesis task complete . --id F0.2`: done.

### C-CLOUD: Cloud provider decision (2026-11-28)

**Owner decision:** Google Cloud (GCP). The owner first asked for a US region. Claude pointed out that the approved spec (NFR-5) requires student data to be stored in India, and that Mumbai is much faster for Indian students (about 20 ms vs about 250 ms). The owner chose:

| Environment | Region | Data allowed |
|---|---|---|
| Staging (testing) | US (cheaper) | Synthetic/test data only: never real students, never restricted source copies |
| Production | asia-south1 (Mumbai) | Real student data, backups, buckets: all stay in India |

**How it's recorded:** Genesis decision `DEC-CLOUD-GCP`, plus notes on tasks C-CLOUD, F0.3, F0.5 and F0.6 (the India-region checks apply to production). The evidence note is `docs/evidence/c-cloud.md`: a pointer only, with no account numbers.

**Clarification, same day: local first, then GCP, per feature.** The owner first said "no billing, everything local". Claude briefly proposed one big cloud go-live in June 2027 (decision `DEC-LOCAL-FIRST`). The owner then clarified: **each feature is built and tested locally first, then moved to GCP as soon as it is finished.** This is recorded as `DEC-LOCAL-THEN-GCP`, which replaces the earlier decision. It matches the approved plan, so the spec and plan did not change.

| Stage of a feature | Where | Cost |
|---|---|---|
| Build, then test (Tilt; `up.sh --ci`) | Laptop k3d cluster | Free |
| Promote: the task's staging and prod gates | GCP staging (US), then production (Mumbai) | GCP billing, with a budget alert |

GCP billing starts with the first platform task promoted to the cloud (F0.3 onward).

**GCP access set up by the owner (2026-11-29, Git Bash):**

| Step | Command | Why |
|---|---|---|
| 1 | `winget install Google.CloudSDK` (PowerShell), then a full VS Code restart | Installs the `gcloud` CLI |
| 2 | `gcloud auth login` and `gcloud auth application-default login` | The first logs in the CLI; the second gives Terraform its own login (ADC) |
| 3 | `gcloud config configurations create rankforge`, then `gcloud config set account <email>` and `gcloud config set project project-7ffc36db-04ee-44fb-afa` | A separate gcloud profile for RankForge. The Google account can also see another person's project, and this keeps the two apart |
| 4 | `gcloud auth application-default set-quota-project project-7ffc36db-04ee-44fb-afa` | Google had picked another project for Terraform's quota and billing; this points it at RankForge |
| 5 | Checks: `gcloud projects describe`, `get-iam-policy`, `billing projects describe` | Confirmed: project ACTIVE, owner has Editor, billing enabled |
| 6 | `genesis gate . C-CLOUD`, `genesis control approve … --gate owner-signoff`, `genesis task complete . --id C-CLOUD` | C-CLOUD closed; F0.3 became the active task |

The `account` line was briefly empty because a command picked "the active account" before one was selected. It was fixed with `gcloud config set account`.

### F0.3: Terraform for GCP (2026-11-29)

**Owner decision:** run **k3s on one small VM** per environment (the same Kubernetes as the laptop's k3d), not GKE. It's the cheapest option and has no load-balancer fee.

**What Claude wrote (nothing created in GCP yet):**

| Part | What it is | Why |
|---|---|---|
| `deploy/terraform/bootstrap/` | Creates the bucket that stores Terraform's memory ("state"), and enables the GCP services used | Terraform must remember what it created. Keeping that in a versioned, private, India-region bucket means two people can't clash, and it survives a laptop loss |
| `deploy/terraform/modules/cluster/gcp_k3s/` | One recipe: private network, firewall, fixed IP, one VM that installs k3s | The same recipe serves staging and prod, so they can't drift apart |
| `envs/staging/` | US region, **spot** VM (cheap; Google may stop it) | Testing with synthetic data only |
| `envs/prod/` | Mumbai, normal VM | Student data stays in India |
| `deploy/checks/rebuild.sh ephemeral` | Builds a throwaway copy, checks k3s is up, deletes it | Proves everything can be rebuilt from code, without ever touching staging or prod |
| `.github/workflows/terraform.yml` | Format and validate checks on every change; plan/apply once CI has GCP access, with manual approval | Changes to the cloud go through review |

**Security:** only web ports 80/443 are public. Admin access (SSH, the Kubernetes API) goes only through Google IAP. VMs use secure boot and a service account with no project permissions.

**Hiccup:** the Google provider download kept failing on the home connection (IPv6 resets). A shared provider cache outside the repo (`TF_PLUGIN_CACHE_DIR`) means it downloads only once.

**Checked locally (free):** `terraform fmt` and `validate` pass for all three roots.

**Steps the owner ran (2026-11-29):**

| # | Command | Why |
|---|---|---|
| 1 | Added `TF_PLUGIN_CACHE_DIR` to `~/.bashrc`; created `~/.cache/rankforge/tf-plugins` and `~/.config/rankforge` | Download the Google provider only once; keep the bootstrap state outside the repo |
| 2 | `terraform -chdir=deploy/terraform/bootstrap init` + `apply -var project_id=… -state="$HOME/.config/rankforge/bootstrap.tfstate"` | Created the 5 GCP services and the private, versioned state bucket `<project>-tfstate` in Mumbai (6 resources). The `-state` deprecation warning is harmless. **Keep that tfstate file**: it is Terraform's record of the bucket |
| 3 | `genesis gate . F0.3 --timeout 1800000` | Ran fmt, validate and clean-tree, plus the rebuild check. That check built a throwaway `rankforge-ephemeral-server`, saw k3s ready in about 4 minutes, and deleted everything |
| 4 | `genesis control approve . F0.3 --gate independent-review …`, then `genesis task complete . --id F0.3`, then `git push` | The owner reviewed the Terraform. F0.3 closed and C-BRAND became active |

**Result:** F0.3 is done. Nothing ephemeral was left running. The only always-on GCP cost so far is the state bucket, which is effectively ₹0.

### C-BRAND: No domain yet (2026-11-29)

The owner decided not to buy a domain until after closed beta (DEC-TEMP-DOMAIN). Until then each server is reached at a free address made from its IP, e.g. `https://34-93-10-20.sslip.io`, and still gets a real Let's Encrypt padlock. Moving to the real domain later is a small config change.

| # | Command | Why |
|---|---|---|
| 1 | `genesis gate . C-BRAND` | Checked that `docs/evidence/c-brand.md` follows the evidence-note rules |
| 2 | `genesis control approve . C-BRAND --gate owner-signoff …` | The owner signed off on the decision |
| 3 | `genesis task complete . --id C-BRAND`, then `git push` | Closed the task; F0.4 became active |

### F0.4: HTTPS and the cluster baseline, built locally (2026-11-29)

**What was built:**
- [deploy/helm/platform/](../deploy/helm/platform/): the 7 namespaces from TDD §17.1, the certificate issuers (Let's Encrypt for GCP, a private local CA for the laptop) and the site certificate.
- [deploy/platform.sh](../deploy/platform.sh) installs Traefik (routing, and redirecting HTTP to HTTPS) and cert-manager (automatic certificates) into `edge`. On GCP it reaches the server only through Google's IAP tunnel.
- k3s's built-in Traefik is switched off, locally and on GCP, so both run the same setup.
- The app moved to namespace `app`. The local address is now **https://rankforge.localhost:8443**.

**Checked:** `bash deploy/local/up.sh --ci` on a freshly rebuilt cluster. API and web answer over HTTPS, verified against the local CA, and HTTP redirects to HTTPS. One fix was needed: Windows' curl can't check revocation for a private CA, so it now checks revocation on a best-effort basis.

### Plan change: develop fully locally (DEC-LOCAL-DEV, 2026-11-29)

**Owner decision:** no GCP servers until local development is finished. Everything runs on the laptop, including the database (Postgres in the local cluster). GCP is used now only for **storage** (GCS buckets in Mumbai), which the laptop uses directly. This replaces per-feature promotion (DEC-LOCAL-THEN-GCP).

**Effect on the plan:**
- Each S0/S1 task's staging and production checks became local checks:
  - `tls-local`, `netpol-local`, `storage-dev`, `restore-local`, `alert-local`, `smoke-local` and `rollback-local`;
  - for F1.6, the two syllabus checks against the local cluster.
- The original staging/prod checks all moved into one new task, **G1 — Go-live on GCP**. G1 runs before closed beta: it creates staging and production, deploys to them, and re-runs every deferred check. C-BETA now depends on G1.
- Genesis has no command for changing an existing task's checks, and it won't reopen the plan while a task is active. So the change was made directly in `.genesis/project.json`, with the same effect as reopening the plan. F0.4 went back to queued and the plan returned to "needs approval". The owner reviews `.genesis/PLAN.md` and approves it with `genesis plan approve`.

**Cost now:** about ₹0 (only the state bucket). GCS storage for development stays at a few rupees a month.

### F0.4 completed (2026-11-29)

An independent review found no blockers, and its 7 robustness fixes went in as commit `6ba5bf8`:
- the IAP tunnel shuts down in the right order;
- a stale kubeconfig is fetched again;
- namespaces are kept on uninstall;
- the kubeconfig file is created private;
- `tls.sh` connects by hostname.

The owner approved the review gate, and F0.4 was completed.

### F0.7: Secrets and network walls (2026-11-30)

From this task on, **the owner writes the code**. Claude explains each step, gives the code to write, and reviews the result. The task was done in five rounds.

**What was built:**
- **Encrypted secrets in git (SOPS + age):**
  - [.sops.yaml](../.sops.yaml) says which files get encrypted, and with which public key.
  - Secret files are stored as `deploy/secrets/<env>/*.enc.yaml`. Only the values are encrypted, so names stay readable.
  - The private key stays on the owner's machine at `~/.config/sops/age/keys.txt` and is never committed.
  - [deploy/secrets/apply.sh](../deploy/secrets/apply.sh) decrypts these files straight into the cluster. Plain values never touch the disk.
  - [deploy/local/up.sh](../deploy/local/up.sh) calls `apply.sh`, so a new cluster gets its secrets back automatically.
- **Secrets encrypted at rest:** k3d now starts k3s with `--secrets-encryption`, the same setting the GCP servers use.
- **Network walls** ([networkpolicies.yaml](../deploy/helm/platform/templates/networkpolicies.yaml), installed by `platform.sh`):
  - `data` blocks everything by default. Only `app` and `workers` may come in, and only on 5432 (Postgres) and 6379 (Redis). The only thing `data` may send out is DNS lookups.
  - `sandbox` can send nothing out and receive nothing.
- **Proof with real traffic:** [deploy/checks/netpol.sh](../deploy/checks/netpol.sh) starts throwaway pods and runs 13 connection checks. They cover:
  - allowed and blocked traffic;
  - a self-check that each target is listening;
  - DNS allowed for `data` and blocked for `sandbox`.

  A probe that can't run counts as a failure, not as "blocked". The script also checks that secrets encryption is on.
- **Leak guards:**
  - [.gitleaks.toml](../.gitleaks.toml) keeps gitleaks' standard rules and allows only Tilt's `tilt-<16 hex>` image tags. Those had been false alarms that failed CI since F0.3.
  - [scripts/check-secrets.sh](../scripts/check-secrets.sh) runs in CI and fails if any file under `deploy/secrets/` is not SOPS-encrypted.
  - `*.dec.yaml` and `*.plain.yaml` are git-ignored.

**Checked:**
- Gates passed: `no-secrets` (gitleaks), `netpol-local` and `clean-tree`.
- Break tests showed the checks catch mistakes. With `app` dropped from policy 2, check 1 failed. With `ml` added, check 8 failed.
- The independent review said "approve with follow-ups", and its findings 1–7 were fixed in `0dd4856`:
  - the check could not run twice in a row;
  - `apply.sh` only worked in an interactive shell;
  - a broken probe counted as "blocked";
  - data's incoming wall was untested;
  - the DNS rule was untested;
  - there was no plaintext-secret guard;
  - `apply.sh` did not pin a cluster.

**Lessons from the rounds:**
- An unsaved editor tab looks done but isn't. Turn on VS Code Auto Save, and check files from the terminal.
- A "deny" test needs an "allow" control. Without one, a broken test looks like a passing one.

**Recorded on the task for later:**
- **Limitation:** locally only Secret objects are encrypted at rest. Disk volumes are not. G1 checks GCP disk and bucket encryption.
- **Notes for F0.5 and F0.6:** the openings Postgres (CloudNativePG) and GCS backups will need through the `data` wall.
- **Smaller review notes:** for example, keep a backup copy of the age key somewhere safe and offline.

### F0.6: Storage buckets (started 2026-11-30)

The owner writes the code, one round at a time. This entry gets a line after each round.

- **Round 1: storage module.** The owner wrote [deploy/terraform/modules/storage/](../deploy/terraform/modules/storage/), which describes:
  - three buckets, `assets`, `corpus-restricted` and `backups`, all created from one table with `for_each`;
  - a `logs` bucket that receives `corpus-restricted`'s access logs and deletes them after 90 days.

  Every bucket is private and can never be made public. `corpus-restricted` and `backups` keep old versions of files. The module also outputs the bucket names.

  Proved by `terraform fmt` and `terraform validate`. Nothing has been created in GCP yet, and nothing has been spent.
- **Round 2: the dev environment.** The owner wrote [deploy/terraform/envs/dev/main.tf](../deploy/terraform/envs/dev/main.tf). It uses the module with env `dev` in `asia-south1`, keeps its state under `envs/dev` in the state bucket, and outputs the bucket names. It also uses the same provider lock file as staging. `envs/dev` was added to the CI validate list.

  `terraform plan` showed 5 resources, all in Mumbai and all private, at an estimated cost under ₹10 a month. Lessons from this round:
  - a `module` block builds resources; an `output` block only shows a value;
  - names in references must match exactly (`logs_bucket`, not `log_bucket`);
  - copying the lock file lets `init` use the cached provider when the download keeps failing.

  **The owner chose not to apply yet** (see the next entry).

### Plan change: create GCS buckets only when needed (DEC-BUCKETS-LATER, 2026-12-01)

**Owner decision:** no buckets now. The storage code is written and validated, but not applied. Postgres needs the `backups` bucket for its continuous backups and its restore drill, so:
- **F0.6** now only covers the storage code. Its gates are `tf-validate-dev`, `tf-fmt`, `clean-tree` and the review. The old `storage-dev` gate moved to F0.6b.
- **F0.5** (Postgres) creates **only the `backups` bucket**, plus the cluster's credential for it. Its new gate `storage.sh dev backups` checks that the bucket is private and in India.
- The new **F0.6b**, just before ingestion (S2), creates `assets`, `corpus-restricted` and `logs`, and checks every dev bucket. S2 now depends on it. The owner gets the apply command at that point.

The plan was revised the same way as for DEC-LOCAL-DEV, by editing `.genesis/project.json` directly, and the owner re-approves it.

### F0.6: Storage buckets (continued, 2026-12-01)

- **Round 3: review fixes.** The owner changed the module in four ways:
  - a `buckets` input (a validated `set(string)`) chooses which buckets to create, and dev sets `buckets = ["backups"]` until F0.6b;
  - the `logs` bucket and its log-writer permission are created only when a chosen bucket is logged, using `count = local.any_logged ? 1 : 0`, so `backups` no longer depends on them;
  - versioned buckets delete old versions after `noncurrent_days` (30), so backups that Postgres has deleted stop being billed;
  - `logs_bucket` uses `one(...)` and is `null` when there's no logs bucket.

  The README now lists `envs/dev` and the storage module.

  Proved by `terraform plan`: **1 to add**, only `…-dev-backups`, private, in Mumbai, with the 30-day rule for old versions. Lessons from this round:
  - `for_each` and `count` can't be used on the same resource;
  - a resource with `count` becomes a list, so references use `[0]`;
  - save every tab, or write from the terminal, and check what's on disk before running anything.

- **Completed (2026-12-01).** Every gate passed on `aa16b5a`: `tf-validate-dev`, `tf-fmt`, `clean-tree`, and `independent-review` (approved by the owner).
  - The reviewer's verdict was "approve with follow-ups". Findings 1, 4, 5 and 6 were fixed in Round 3.
  - Before F0.6b's apply: check the org policy on the log-writer group, and choose between GCS usage logs and Cloud Audit Data Access logs for "who read the corpus".
  - Noted on F0.5: the backups service account and the network opening to GCS.
  - Noted on G1: prod backup protection and a private CDN origin for `assets`.
  - **Nothing has been created in GCP. Spend so far: ₹0.**

### F0.5: Postgres and its backups (started 2026-12-01)

**Design:**
- CloudNativePG 1.30, with the **Barman Cloud Plugin** for backups to GCS. The built-in GCS backups are deprecated and will be removed in 1.31.
- The standard Postgres 16 image, which already includes pgvector.
- A read-only check of the org policies found that service-account keys are allowed and the log-writer group is allowed. The second result also clears F0.6b's first open question.

- **Round 1: a backups identity.** The owner added a **service account** (`rf-dev-backups`) to the storage module. It has one permission, `roles/storage.objectAdmin`, on the backups bucket only, and like the logs bucket it uses `count`: it exists only when `backups` is chosen. Its email is passed out as `backups_sa_email`.

  The SA's key will be made with `gcloud`, not Terraform, so it never lands in Terraform state.

  Proved by `terraform plan`: **3 to add** (the bucket, the SA, the permission). Nothing has been applied yet.
- **Round 2: the first thing created in GCP.** After seeing the cost estimate (about ₹10–20 a month once Postgres is backing up; ₹0 while the bucket is empty), the owner applied the dev root. That created `…-dev-backups`, `rf-dev-backups` and its permission.
  - **The key.** The owner created the SA key with `gcloud` in a temporary folder outside the repo, piped it through `kubectl create secret --dry-run` into `sops encrypt`, and deleted the temporary file. Only [deploy/secrets/local/backups-gcs.enc.yaml](../deploy/secrets/local/backups-gcs.enc.yaml) exists, encrypted. The SA has exactly one key.
  - **The check.** The owner wrote [deploy/checks/storage.sh](../deploy/checks/storage.sh), the gate `storage-dev-backups`. For each bucket it checks five things: it's in India, public access is prevented, uniform access is on, versioning is as designed, and there are no `allUsers` or `allAuthenticatedUsers` members. A missing bucket fails.

  Proved by `storage.sh dev backups`: 5 `ok` lines. A made-up bucket name fails with exit code 1.
- **Round 3: Postgres runs, and backs itself up to India.**
  - `platform.sh` now installs the CloudNativePG operator (1.30.2) and the Barman Cloud plugin (0.16.0) in `cnpg-system`.
  - The owner wrote the `Cluster` in the new [deploy/helm/postgres/](../deploy/helm/postgres/) chart: Postgres 16 with pgvector, `archive_timeout: 5min` for the 5-minute RPO, and the plugin as WAL archiver. The chart also has the `ObjectStore` (the bucket, the SOPS key, gzip, 14-day retention) and a daily `ScheduledBackup`.
  - The owner added two network walls in `data`: the operator may reach Postgres pods on 8000/5432, and Postgres pods may call out on 443 (GCS) and 6443 (Kubernetes API). Both apply only to pods labelled `cnpg.io/cluster`.
  - `up.sh` installs the chart and waits for the cluster to be ready.

  **First run:** Google answered `403 … does not have storage.buckets.get`. Barman checks that the bucket exists before writing, and `objectAdmin` covers files but not the bucket itself. The fix was `roles/storage.legacyBucketReader` on the same bucket: see the bucket and list its files, nothing more. It was added to the module and applied (1 to add, free).

  Proved by:
  - `Cluster in healthy state`;
  - a base backup `completed`;
  - `pg_stat_archiver` showing WAL files archived;
  - `base/` and `wals/` present in `gs://…-dev-backups/local/pg/`;
  - `vector 0.8.7` in the `rankforge` database;
  - `netpol.sh local` still passing.

  Lessons:
  - a bad save from an editor tab can silently undo a fix, so revert the tab when VS Code says the file on disk is newer;
  - a 403 from Google means the network path works and only the permission is missing;
  - `helm lint` checks YAML, not whether a `Cluster` is valid.
- **Round 4: the restore drill.**
  - **One folder per cluster.** A rebuilt cluster can't archive into a folder that already holds another cluster's WAL. So `serverName` is now required by the chart, and `up.sh` sets it to `pg-` + the first 8 characters of the `kube-system` UID (today `pg-ac167aad`).
  - **The drill.** The owner wrote the restore half of [deploy/checks/restore-drill.sh](../deploy/checks/restore-drill.sh) (the gate `restore-local`). The script:
    1. checks the bucket is in India;
    2. takes a fresh base backup;
    3. writes a marker row and waits for its WAL to be archived;
    4. restores into a throwaway namespace from base backup + WAL, with the key from SOPS and no `plugins:` section, so the copy never archives;
    5. requires the marker to be present.

    The namespace is deleted at the end. The steps are written up in [docs/runbooks/restore.md](runbooks/restore.md).

  **First run** exited silently: `export MSYS_NO_PATHCONV=1` in the skeleton breaks the Windows `gcloud` launcher, and `set -e` stopped the script without a message. The line was removed, and a missing project now prints `FAIL`.

  Proved by `restore-drill.sh local`: WAL archived after 287 s (RPO 300 s), restored in 78 s (RTO 4 h), marker present, so WAL replay works.

  Lesson: `export MSYS_NO_PATHCONV=1` changes how every program below it starts on Windows, so only set it where a path argument really needs it.
- **Round 5: Alembic.**
  - SQLAlchemy 2, Alembic and psycopg 3 were added with `uv add`.
  - The owner generated [apps/api/alembic.ini](../apps/api/alembic.ini) and `migrations/` with `alembic init`, and wrote `database_url()` in [env.py](../apps/api/migrations/env.py). It takes the address only from `DATABASE_URL` (no URL or password in any file), stops if that is missing or empty, and changes `postgresql://` (CloudNativePG's form) to `postgresql+psycopg://`.
  - Migration files are named `m<rev>_<slug>.py`, because mypy rejects module names that start with a digit.
  - The template was updated to modern type hints, so new migrations pass ruff.
  - Migration `0001 baseline` is empty, to prove the chain works.

  Proved by:
  - ruff and mypy clean;
  - `upgrade head --sql` ending in `INSERT INTO alembic_version … ('0001')`;
  - a real run against local Postgres (`Running upgrade -> 0001, baseline`, then `alembic_version` = `0001`).

  **The real run (Claude ran it, 2026-12-03).** The checks above never touch a database. Only a real run proves the whole path works: `env.py` reads the URL, psycopg 3 connects, the login is accepted, Alembic creates its table and records `0001`.

  | Command | What it does |
  |---|---|
  | `kubectl -n data port-forward svc/pg-rw 15432:5432 &` | Opens a tunnel from the laptop's port 15432 to Postgres inside the cluster. Postgres has no address outside the cluster, and this goes around the `data` network walls only for this one session. |
  | `export DATABASE_URL="postgresql://rankforge:$(kubectl … get secret pg-app … \| base64 -d)@127.0.0.1:15432/rankforge"` | Builds the address from CloudNativePG's generated password. The password goes from the secret straight into a variable, never to the screen or a file. |
  | `uv run alembic -c apps/api/alembic.ini upgrade head` | Applies every migration not yet recorded. It created `alembic_version` holding `0001`. This is the only change made to the database. |
  | `kubectl exec pg-1 … psql -tAc "select version_num from alembic_version"` | Reads the result from inside the pod, without the tunnel, because the tunnel had already closed. It printed `0001`. |
  | `kill $PF; unset DATABASE_URL` | Closes the tunnel and forgets the password. |

  A second `upgrade head` (to show that a repeat run does nothing) hung and was stopped: on Windows the tunnel had closed after the first connection. That check moves to Round 6, where the job runs in the cluster.

  Review fixes on the first draft: `os.environ` was called as a function, the variable name was wrong, a missing URL returned text instead of stopping, and `startswith` was misspelled.

  Note: on Windows, `kubectl port-forward` closes after the first connection, so migrations are only a one-shot run from a laptop. Round 6 runs them in the cluster.
- **Round 6: migrations run in the cluster, with credentials from SOPS.**
  - **The password.** The owner made the database password once (`openssl rand -hex 24`, kept only in a shell variable) and stored it in two SOPS files:
    - `pg-owner` (namespace `data`, basic-auth), read by the operator;
    - `db` (namespace `app`), which holds `DATABASE_URL` for the app side.
  - **Who sets it.** The Cluster now lists `rankforge` under `managed.roles` with `passwordSecret: pg-owner`, so the operator sets and keeps that password. CloudNativePG's generated `pg-app` secret is no longer the source of truth.
  - **The Job.** The owner wrote [migrate.yaml](../deploy/helm/app/templates/migrate.yaml): a Job in the API image running `alembic upgrade head`, with `DATABASE_URL` from `db`.
    - It is a Helm `pre-install,pre-upgrade` hook, so CD migrates before the new API rolls out.
    - Locally, the [Tiltfile](../Tiltfile) starts the API only after `migrate` succeeds.
    - It is rendered only when `components.postgres.enabled` (on in `values-local.yaml`).
    - 3 tries, 10-minute limit.

  The first draft was a renamed copy of the API Deployment and Service (wrong kind, probes, no command or `DATABASE_URL`). It was rewritten as a Job.

  Proved by `up.sh --ci`:
  - the operator reports `rankforge` reconciled with a password from `pg-owner`;
  - `job/migrate` succeeded, logging in with the new password, and logged no `Running upgrade` because `0001` was already applied. This is the repeat-run check from Round 5.
  - `alembic_version` = `0001`;
  - the API is Running after the Job completed;
  - `check-secrets` ok with the new files.
- **Gate run 1 (2026-12-04):**
  - `storage-dev-backups`: pass;
  - `restore-local`: pass (WAL after 286 s, restore 86 s);
  - `clean-tree`: **fail**, because `.mypy_cache/` and `.ruff_cache/` were in the repo. Claude's shell doesn't load `~/.bashrc`, so its Round 5 lint run wrote caches into the repo. They were deleted, and Claude now sets the cache folders itself.
- **Independent review: "approve with follow-ups", nothing blocking.** The owner asked Claude to fix findings 1–7 at once (Round 7). Findings 8–11 went to G1 as notes.
- **Round 7: review fixes (made by Claude, at the owner's request).**
  1. The drill now fails if the marker's WAL arrives after the RPO. It used to pass up to 60 s late.
  2. `archive_timeout` went from 5 min to 2 min. Before, the timeout alone used the whole RPO; both drills took 286–287 s against 300. It's applied to the live cluster (`show archive_timeout` = `2min`).
  3. The drill's marker table moved to its own schema, `drill.restore_drill`, so Alembic autogenerate will never propose dropping it. The old `public.restore_drill` (2 marker rows) was dropped.
  4. The owner password now comes only from SOPS. `bootstrap.initdb.secret: pg-owner` means new clusters get no generated `pg-app`. The stale `pg-app` on the live cluster, which held a different password (checked by hash), was deleted, and the operator didn't recreate it. The migrate Job still logs in. Rotation (change both SOPS files) is in the runbook.
  5. The drill no longer exits without a message: every `kubectl exec` has `|| die`. A `failed` backup stops the drill at once instead of after 15 minutes. It uses the cluster's `currentPrimary`, not `pg-1`.
  6. The drill deletes its `Backup` object on exit.
  7. `storage.sh` reports `FAIL … cannot read its IAM policy` instead of exiting silently. The indentation was also tidied.

  G1 notes added from the review:
  - helm `--timeout` of at least 11 minutes;
  - 5432 between Postgres pods once there are several instances, and narrower egress;
  - a prod disk-region check, Workload Identity and backup retention protection;
  - the image pinned by digest.
- **Gate run 2 (2026-12-04):** all three passed (WAL after **103 s**, down from 286 s, thanks to the 2-minute `archive_timeout`; restore 76 s).
- **Round 8: the G1 follow-ups that can be done locally (made by Claude, at the owner's request).**
  - **8. Migrate timeout.** The Job's `activeDeadlineSeconds` went from 600 to 270, so it fails on its own, with logs, before Helm's default 5-minute wait. CD needs no special `--timeout`. A migration longer than that must be split or done online.
  - **9. Replication.** New policy `allow-postgres-replication`: Postgres pods may reach each other on 5432, both ways. Proved by running 2 instances for a short time: `pg-2` was `streaming` from `pg-1`, then scaled back to 1. `netpol.sh local` is still ok.
  - **10. Backup protection.** GCS keeps deleted files for 7 days (soft delete), even against a leaked writer key. That setting is now written in the storage module (`terraform plan`: no changes) and checked by `storage.sh` as check 6.
  - **11. Image digest.** The Postgres image is pinned by digest (`…@sha256:fd5815e5…`), which is the same image that was already running.

  **Still in G1** (they need GCP servers or a different network plugin):
  - egress restricted by domain name;
  - a check in the prod drill that the database disk is in asia-south1;
  - Workload Identity instead of the SA key file;
  - a bucket retention policy for prod.

### F0.5 completed (2026-12-04)

The gates passed on the final code:
- `storage-dev-backups`: 6 checks, including soft delete;
- `restore-local`: WAL archived after 103 s against a 300 s RPO, restored in 77 s against a 4 h RTO, marker replayed;
- `clean-tree`.

The independent review ("approve with follow-ups") had 11 findings:
- 1–7 were fixed in Round 7;
- 8 and 11 were fixed in Round 8, and 9 and 10 partly.

The owner approved the review gate, and F0.5 was completed.

What exists now:
- local Postgres 16 with pgvector, the owner password only in SOPS, and WAL to the India backups bucket every 2 minutes or sooner;
- a daily base backup;
- a restore drill with a runbook;
- Alembic migrations run by a Job before the API starts.

**Open for G1** (the owner's instruction is to show these first and fix them only after approval):
- egress by domain name;
- a prod disk-region check;
- Workload Identity instead of the key file;
- a prod bucket retention policy.

Next task: **F0.8** (Prometheus, Grafana, Alertmanager).

### F0.8: Metrics and alerts (started 2026-12-04)

**Design:**
- `kube-prometheus-stack` 94.5.0 (Prometheus, Alertmanager v0.35.1, Grafana 13) in `observability`, installed by `up.sh` after the SOPS secrets.
- Trimmed for the laptop: 2-day retention, memory limits. The k3s-internal scrapers (etcd, scheduler, controller-manager, proxy) are off, because they would only raise false alerts.
- **Alerts go to Discord** (the owner's choice). The webhook URL exists only in SOPS (`alertmanager-discord`) and is mounted as a file (`webhook_url_file`). The Grafana admin password is in SOPS too (`grafana-admin`).

- **Round 1: the stack, routed to Discord.**
  - The owner created a private Discord server with an `#alerts` webhook. The URL was read with `read -rs`, so it was never shown or pasted, and piped straight into SOPS.
  - The owner wrote the Alertmanager config:
    - default receiver `discord`;
    - grouped by alert name and namespace (30 s / 5 min / 4 h);
    - `Watchdog` routed to a `"null"` receiver, so the always-firing pipeline check never reaches people;
    - `send_resolved`.
  - Review fixes:
    - the first draft copied the hint's bullets as YAML;
    - the second sat 2 spaces too deep (under `alertmanagerSpec`, so the chart ignored it). The proof was that Helm's generated config had no `discord`;
    - it also had `receiver: null` unquoted, which is YAML's "nothing", so Watchdog would have gone to Discord.

  **First run:** Grafana was `OOMKilled` at Claude's 256 Mi limit. Grafana 13 needs more just to start, so the limit is now 512 Mi.

  Proved by:
  - all 6 pods Running;
  - `amtool check-config`: `SUCCESS`, 2 receivers;
  - the webhook file mounted in the pod;
  - Alertmanager's Discord counters at 0 sent and 0 failed (nothing has fired yet).

  The cluster now uses 4.3 GB of Docker's 7.6 GB, up from 1.8 GB.

  Lesson: Git Bash rewrites `/etc/...` arguments into Windows paths, even when the path is inside a pod. Prefix that one command with `MSYS_NO_PATHCONV=1`.

- **Round 2: scrape Postgres, the RankForge alert rules.**
  - New chart `deploy/helm/observability` (`rankforge-observability`), installed by `up.sh` after the stack:
    - PodMonitor `postgres`: every `cnpg.io/cluster` pod in `data`, port `metrics` (9187);
    - PrometheusRule `rankforge`, with 4 alerts:

      | Alert | Fires when | For | Severity |
      |---|---|---|---|
      | `PostgresDown` | `cnpg_collector_up` is 0 or missing | 2 min | critical |
      | `PostgresWALArchivingFailing` | archiver failures rose in 10 min | 5 min | critical |
      | `PostgresBackupTooOld` | newest base backup older than 26 h | 30 min | warning |
      | `APIUnavailable` | api has 0 available replicas, or the series is missing | 2 min | critical |

  - Metric choices, read from the live pods:
    - backup age uses the Barman plugin's `barman_cloud_cloudnative_pg_io_last_available_backup_timestamp`, because CNPG's own `cnpg_collector_last_available_backup_timestamp` is always 0 when backups go through the plugin;
    - WAL alerts on failures, not on "seconds since last archive", because an idle database rightly archives nothing.
  - NetworkPolicy 8, `allow-prometheus-scrape`: Postgres pods accept 9187 only from Prometheus pods in `observability`.
  - Review fix: the owner's first PodMonitor had the wrong API group (`coreos.com`), no `kind`, its `name` outside `metadata`, and a malformed `namespaceSelector`. Claude supplied the corrected file.

  Proved by (2026-12-05):
  - `helm lint`: no warnings;
  - Prometheus target `observability/postgres` (pg-1:9187) `up = 1`, so the scrape passes NetworkPolicy 8;
  - rule groups loaded: `rankforge.postgres` 3 rules, `rankforge.app` 1, none pending;
  - live values: `cnpg_collector_up` 1, archiver failures 0, newest backup 0.08 h old, api 1 replica;
  - `netpol.sh local`: ok;
  - **live alert:** api scaled to 0 at 08:44:20 UTC, so `APIUnavailable` fired and reached `#alerts` at 08:47:53 (2 min `for` + scrape and evaluation + 30 s `group_wait`). Scaled back at 08:48:01, and the resolved message was sent at 08:52:46 (next 5 min group interval). Discord counter 2 sent, 0 failed.

  Lesson: the Prometheus 3 image has no `wget`. Query it with `promtool query instant http://localhost:9090 '<expr>'` inside the pod.

- **Round 3: the gate check, `deploy/checks/alert.sh local`.**
  - Claude wrote the checks that read state. Each one fails with the next thing to look at:
    1. routing: `RankForgeAlertTest` goes to `discord`, Watchdog goes to `null` (`amtool config routes test`);
    2. the 4 RankForge rules are loaded, and Postgres is being scraped (`promtool query instant`);
    3. Watchdog is present in Alertmanager, so Prometheus delivers alerts to it.
  - The owner wrote the delivery test:
    - Part A sends `RankForgeAlertTest` with a new `run=<epoch>` label each run (so the 4 h `repeat_interval` never swallows it as a duplicate) and a 2 min end time, so it resolves by itself;
    - Part B polls Alertmanager's own Discord counters for 120 s. A rise in failures stops it at once; a rise in sent passes.
  - Review fixes:
    - `END= "$(date …)"`: the space after `=` made bash run the timestamp as a command (`command not found`, stopped by `set -e`, nothing sent);
    - no `--start`: Alertmanager then copies the end time into `startsAt`, so the message claimed the alert started 2 min after it was sent. Now `--start` is set as well.

  Proved by the owner's run (2026-12-05 10:40 UTC): 4 `ok` lines, Discord counter 2 → 3, 0 failures.

  Lesson: an alert sent with only an end time gets `startsAt = endsAt`. Always give amtool both.

- **Gate run 1 (2026-12-05):** `alert-local` and `clean-tree` passed at `0753b27`.

- **Independent review: 11 findings.** The owner approved fixing 8 now; the other 3 are recorded on G1 (see below). Claude made the fixes.

  | # | Finding | Fix |
  |---|---|---|
  | 1 (high) | The gate counted `alertmanager_notifications_total`, which rises **before** each attempt, so a Discord 5xx or blocked egress still "passed". | It now counts successful HTTP requests (`notification_requests_total` minus `_failed_total`), and any rise in failed requests fails it. |
  | 2 | A failed metrics read became "0 0", which could cause a false pass. | `counters()` reads into a variable and returns an error if the scrape fails or no Discord series exists. |
  | 3 | Test alerts shared a group with the last run (`group_by: [alertname, namespace]`): a re-run within about 5 min could time out, or pass on the previous run's "resolved" send. | Own route: `RankForgeAlertTest` goes to receiver `discord-test`, `group_by: [run]`, `group_wait: 5s`, no resolved message. The gate checks this route. |
  | 4 | `increase(failed_count[10m]) > 0` with `for: 5m` paged critical on one failure that a retry fixed. | `last_failed_time > last_archived_time` (still failing now), for 5 min. |
  | 5 | `APIUnavailable`'s `absent()` fired locally before Tilt's first build, and after `tilt down`. | New chart value `apiMissingAlerts` (default true); `up.sh` sets it false. |
  | 8 | Grafana peaked at 412 of 512 Mi. | Limit raised to 768 Mi. |
  | 9 | A failed Prometheus/Alertmanager query stopped the gate with no FAIL line. | Every query goes into a variable, with `\|\| die "cannot query …"`. |
  | 10 | `PostgresBackupTooOld` went silent if the plugin's metric disappeared. | Added `or absent(…)`. |

  Recorded on G1 (staging/prod only; the owner sees them before any fix, as with the F0.5 items):
  - (6) the `observability` namespace has no NetworkPolicies;
  - (7) Watchdog goes to `null`, so there's no outside heartbeat check (dead-man's switch);
  - (11) `PostgresDown` pages per pod, even for a replica.

  Proved by:
  - `helm lint` ok; the rendered output has `absent` in APIUnavailable only when `apiMissingAlerts=true`;
  - both charts upgraded; `amtool config routes test` shows the test alert goes to `discord-test`; 4 rules loaded; the new archiving expression is empty on the healthy database;
  - `alert.sh local`: delivered after **11 s** (was about 35 s), successful Discord requests 9 → 10, 0 failures;
  - Grafana's restart raised two pending warnings (`TargetDown`, `KubePodNotReady`). They cleared within about 2 min, well under their 10–15 min `for`, so nothing was sent.

  Lesson: `alertmanager_notifications_total` counts attempts, not deliveries. To prove a message arrived, use `alertmanager_notification_requests_total` minus `alertmanager_notification_requests_failed_total`.

- **Gate run 2 (2026-12-05):** `alert-local` and `clean-tree` passed at `9981698`.
- **Sign-off:** F0.8 is low risk and has no `independent-review` gate (the approve command answered `unknown gate`). The review was an extra step. The owner signed off on its outcome, recorded as a note on the task.

**F0.8 completed (2026-12-05).**
- Prometheus, Alertmanager and Grafana run in `observability`.
- Postgres and the API are watched by 4 RankForge alerts.
- Alerts reach `#alerts` on Discord, with the webhook held in SOPS only. `alert.sh local` proves real delivery on every run.

Next task: **F0.9** (CD).

### F0.9: Continuous delivery (started 2026-12-05)

**Design:**
- **One deploy script, `deploy/deploy.sh <env> [sha]`, used both locally and by CI.** It runs `helm upgrade --install` with the images CI's `push-images` job already built (`ghcr.io/siva-rgb/rankforge_ai/{api,web}:<sha>`, public, so no pull secret).
- **Settings per environment** live in `deploy/env/<env>.env`.
- Helm runs the migrate hook first. `--rollback-on-failure` (Helm 4's name for `--atomic`) restores the previous release if anything fails.
- **Locally, the app is run by Tilt or by CD, never both.** Helm won't adopt objects Tilt created, so `deploy.sh local` refuses until `tilt down` has been run. Postgres and monitoring are untouched either way.
- Rounds:
  1. `deploy.sh` and `local.env`;
  2. `templates/jobs/` (migrate + a generic seed Job);
  3. `smoke.sh` (the deployed `/version` must equal `git HEAD`);
  4. `rollback.sh`;
  5. `cd.yml`, switched off until G1 like `terraform.yml`.

- **Round 1: `deploy/deploy.sh` and `deploy/env/local.env`.**
  - Claude wrote the settings file and the guards:
    - refuse while Tilt owns the namespace;
    - the SHA must be a full 40-character commit ID, because a short one could match more than one commit, and image tags must match exactly.
  - The owner wrote:
    - Part A, the image check (`docker manifest inspect` for api and web, before Helm touches anything);
    - Part B, the `helm upgrade --install`, with `--set` overriding `values-local.yaml`'s Tilt images, and the revision read from `helm history -o json`.
  - Review fix: the first paste put a second copy of Part A where Part B belonged. The script printed `ok` and deployed nothing, which `helm list` (empty) showed.

  Proved by (2026-12-05):
  - `tilt down`, then `deploy.sh local`: revision 1 `Install complete`. api and web run `ghcr.io/…:3593ea2…`, and the migrate Job ran from the same image;
  - `https://rankforge.localhost:8443/version` returns `{"sha":"3593ea28…"}`, equal to `git rev-parse HEAD`;
  - a second run: revision 2 `Upgrade complete` in 19 s, and the migrate hook ran again (6 s).

  Note: Claude ran `docker logout ghcr.io` while checking that the images are public. Nothing in the project needs that login.

- **Round 2: `templates/jobs/` (migrate + generic seed).**
  - `migrate.yaml` moved into `templates/jobs/` with `git mv`, so its history is kept.
  - New `jobs/seed.yaml`:
    - same shape as migrate (API image, `DATABASE_URL` from Secret `db`, same security contexts, 270 s deadline);
    - hook `post-install,post-upgrade`, so the order is always migrate → app → seed;
    - `command` comes from `jobs.seed.command` in each environment's values (`toJson`). An empty list (the production default) means no Job.
  - Claude wrote the values:
    - `values.yaml` documents what each environment may seed: staging synthetic only, prod reference data only;
    - local runs `alembic current`, a read-only check that the Job reaches the migrated database, until slice S1 brings real seed data;
    - the Tiltfile runs `seed` after `migrate`.
  - The owner moved the file and wrote `seed.yaml` (Claude supplied the file on request).

  Proved by (2026-12-06):
  - `helm lint` ok;
  - local values render 2 Jobs (migrate `pre-*`, seed `post-*`); the default values render no seed Job;
  - `deploy.sh local` gave revision 3 at `4949c97`: migrate ran 12:08:28–12:08:44, then seed 12:08:58–12:09:04 and logged `0001 (head)`.

- **Round 3: `deploy/checks/smoke.sh local [path]` (the `smoke-local` gate; CD will run it after each deploy).**
  - Claude wrote the setup:
    - arguments, and the path must start with `/`;
    - the expected SHA is `git HEAD`, or `EXPECT_SHA` (for `rollback.sh`);
    - HTTPS is verified against the cluster's local CA (no `-k`), with host and port taken from `local.env`;
    - a `get` helper.
  - The owner wrote (Claude supplied the code on request):
    - Part A: retry for 60 s until `/healthz` is ok **and** `/version` contains the expected SHA. A failed request during a rollout counts as "not yet". The FAIL message shows what the site actually reported;
    - Part B: `[path]` must answer 200, and `/` must contain "RankForge AI".

  Proved by (2026-12-06):

  | Run | Result |
  |---|---|
  | cluster on `4949c97`, HEAD `dee2a20` | FAIL `runs '…4949c97…', expected sha dee2a20…`, with health ok: a healthy but wrong version is caught |
  | `deploy.sh local` | revision 4 at `dee2a20` |
  | `smoke.sh local` | ok |
  | `smoke.sh local /healthz` | ok |
  | `smoke.sh local /nope` | FAIL `/nope answered 404` |

- **Round 4: `deploy/checks/rollback.sh local` (the `rollback-local` gate).**
  - Claude wrote the setup:
    - helpers that reuse `deploy.sh` and `smoke.sh` (with `EXPECT_SHA`);
    - GOOD = HEAD and BAD = HEAD~1, both CI-built;
    - an EXIT trap that redeploys GOOD if the test stops partway, so the cluster is never left on the old version.
  - The owner wrote (Claude supplied the code on request):
    - Part A: deploy GOOD, smoke it, and save its revision; then deploy BAD and smoke that it really is live, otherwise the rollback would prove nothing;
    - Part B: `helm rollback` to the saved revision with `--wait`, timed; smoke GOOD from outside over HTTPS; then check that Helm's newest revision says `Rollback to <rev>`, a new revision rather than rewritten history.
  - Design note, in the script header: `helm rollback` does not run the migrate hook (`pre-install/pre-upgrade` only), so the old app runs against the newest schema. Every migration must keep the previous version working (expand/contract).

  Proved by (2026-12-07):
  - Helm history: 5 `Upgrade complete` (GOOD `8a16416`), 6 `Upgrade complete` (BAD `dee2a20`, 65 s later), 7 `Rollback to 5`, 23 s after BAD;
  - afterwards, `smoke.sh local` shows `/version` is `8a16416` = HEAD.

- **Round 5: `.github/workflows/cd.yml` (CD pipeline, switched off until G1).**
  - Claude wrote the frame:
    - a `workflow_run` trigger: CD starts only after the `ci` workflow passes on `main`;
    - `SHA` = the commit CI tested, and the checkout uses that commit, so the chart, the scripts and the images all match;
    - `concurrency: cd` without cancelling, so deploys queue and are never killed partway;
    - the switch `vars.CD_ENABLED == 'true'`;
    - GCP access through Workload Identity (`id-token: write`, no keys);
    - tool setup (gcloud, helm, kubectl, terraform);
    - a G1 note listing what must be done before switching CD on.
  - The owner wrote (Claude supplied the code on request):
    - Part A: the staging steps `deploy.sh staging "$SHA"` and `smoke.sh staging`, with `EXPECT_SHA` set to the commit CI tested;
    - Part B: a `production` job with `needs: staging` and `environment: production` (a manual approval in GitHub), running `deploy.sh prod` and `smoke.sh prod`.

  Proved by (2026-12-07): the YAML parse gives 2 jobs:
  - `staging` (no needs) and `production` (`needs: staging`), with the same `if`;
  - each job's step list ends with `deploy` and `smoke`, with arguments matching its environment;
  - `EXPECT_SHA` is set on both smoke steps.

  The workflow can't run before G1: the switch is off, and `workflow_run` fires only on `main`.

- **Gate run 1 (2026-12-07) at `a2ac42d`.**
  - `smoke-local` and `rollback-local` passed.
  - `clean-tree` failed on `.github/modernize/`. A VS Code extension ("GitHub Copilot modernization", `vscjava.migrate-java-to-azure`) wrote its agent hooks and telemetry scripts into the repo and kept recreating them.
  - The owner chose to uninstall the extension; Claude ran the uninstall and stopped its leftover processes, and the owner reloaded VS Code and deleted the folder.
  - The gates were rerun at `a2ac42d`, and all three passed (rollback in 9 s, revision 17 `Rollback to 15`).

- **Independent review (2026-12-07).** A separate agent was given the code only. The owner approved "fix all now", so Claude made the fixes:

  | # | Finding | Fix |
  |---|---|---|
  | 1 | HIGH: `workflow_run`'s `branches: [main]` matches only the branch name, so a fork PR from a branch called `main` could start CD and run its own code with GCP access. | New job `newest`, whose `if:` also requires `event == 'push'`, `head_branch == 'main'` and that the head repository is this repo. |
  | 2 | CI runs can finish out of order, so CD could deploy an older commit after a newer one. | `newest` deploys only the current tip of `main`, or else skips with a notice. Production re-checks this after approval and fails if the commit is stale. |
  | 3 | `rollback.sh`'s BAD = HEAD~1 breaks once HEAD adds a migration: the older image's migrate hook can't handle a newer schema. | BAD is the newest earlier commit (up to 10 back) with the same `apps/api/migrations` and with CI-built images. `deploy.sh`'s header documents: go back with `helm rollback`, not by deploying an old SHA. |
  | 4 | `deploy.sh` used the working tree's chart with another commit's images. | The chart and values now come from `<sha>` itself (`git archive`), so uncommitted edits never reach a cluster. |
  | 5 | HEAD~1 may have no images (several commits in one push). | Covered by the BAD selection in 3. |
  | 6 | Workflow-level concurrency meant a waiting production approval blocked staging. | Job-level groups `cd-staging` and `cd-production`. |
  | 7 | With an unreachable cluster the Tilt guard passed, and the failure message claimed "previous release restored". | An explicit cluster check first. The message now reads "Helm undoes a failed upgrade, check `helm history`". |
  | 8 | A failed revision lookup exited with no message. | `deploy.sh` now dies with a message; `rollback.sh`'s `rev()` validates the number. |
  | 9 | `smoke.sh` matched loosely: `EXPECT_SHA=a2` matched anything, and any `"ok"` counted. | It requires a 40-character `EXPECT_SHA` and matches `"sha":"<sha>"` and `"status":"ok"` exactly. |
  | 10 | An empty CA file was reported after 60 s as "runs nothing". | `[ -s "$ca" ]` check. |
  | 11 | The 60 s retry can take about 83 s. | No change (harmless). |
  | nits | `persist-credentials`, timeouts; a seed failure rolls back the release; the local seed (`alembic current`) only proves the connection to the database. | `persist-credentials: false` and `timeout-minutes` in `cd.yml`. `values.yaml` now says that a failing seed fails the release and that `alembic current` exits 0 on an unmigrated database (the Round 2 wording "reaches the migrated database" overstated it). `rollback.sh`'s restore trap now smoke-checks GOOD. |
  | G1 | Local-only pieces: `--resolve 127.0.0.1` and the local CA, `BASE_URL` with no port, unauthenticated GHCR checks, Terraform state access; consider staging reviewers and SHA-pinned actions. | Added as a G1 note. |

  Found while testing the fixes:
  - `kubectl get --raw /readyz` returns NotFound on this cluster, so the cluster check reads namespace `default` instead;
  - a one-off GHCR failure showed up as "image not found", so the image check now tries 3 times.

  Proved by (2026-12-07, before the commit):
  - `EXPECT_SHA=a2` gives FAIL `must be a full 40-character commit id`;
  - an unknown SHA gives FAIL `not in this clone`;
  - `deploy.sh local` (chart from `git archive`) reached revision 18;
  - `rollback.sh local` chose BAD `e044929` (same migrations, images present): 19 GOOD, 20 BAD, 21 `Rollback to 19`, in 12 s;
  - `cd.yml` parses as `newest` → `staging` → `production`, with no workflow-level concurrency;
  - `helm lint` ok.

- **Gate run 2 (2026-12-07) at `d1facb0`, the review fixes, deployed first as revision 23.** All three gates passed:
  - `smoke-local`: exact `"sha"` match for `d1facb0`;
  - `rollback-local`: GOOD `d1facb0` (revision 24), then BAD `a2ac42d` (revision 25, chosen by the new same-migrations rule), then rolled back in 3 s (revision 26, `Rollback to 24`);
  - `clean-tree`: ok.
- **Sign-off:** the owner approved the `independent-review` gate (`control approve`, `--human siva-rgb`).

**F0.9 completed (2026-12-07).**
- `deploy.sh` deploys CI-built images of an exact commit, with that commit's chart, and Helm undoes a failed upgrade.
- Migrate runs before the app and seed after it.
- `smoke.sh` proves the live commit over HTTPS.
- `rollback.sh` proves that one `helm rollback` restores the good release, in seconds.
- `cd.yml` will deploy staging and then, after approval, production. It is switched off until G1, which holds the list of what must be done first.

Next code task: **F1.1** (Exam Pack schema and loader). C-SME-PHY, owner paperwork, runs in parallel.

### F1.1: Exam Pack schema and loader (started 2026-12-07)

**Design:**
- **An Exam Pack (`exam_packs/<exam>/pack.yaml`, TDD §4.1) is one exam's whole configuration.** It covers stages, paper patterns, decimal scoring, languages, pricing and the extension points X-1 to X-12. Core code reads only the Pydantic models in `packages/core/exam_pack/`, never exam names, so a new exam is a new YAML file, not a code change.
- **House rules for every model:**
  - `extra="forbid"`: a misspelt key is an error, never silently "unset";
  - `frozen=True`: a loaded pack is read-only;
  - marks are `Decimal` with at most 3 decimal places (R-5; Postgres `NUMERIC(6,3)` in F1.3), so `-0.333` stays exact;
  - plugin codes are plain strings. The plugin registry (F1.2) checks that they exist.
- **The loader's errors name the file and the field,** for example `pack.yaml: stages[0].patterns[0].scoring.MCQ_SINGLE.wrong: …`.
- Rounds:
  1. the models;
  2. checks across fields;
  3. the loader (YAML, duplicate keys, error format);
  4. tests and fixtures (JEE, NEET-shaped, RRB-shaped, broken packs).

- **Round 1: `packages/core/exam_pack/schema.py` (the models).**
  - Claude wrote:
    - the base `_Model`;
    - the shared field types: `UpperCode`, `PluginCode`, `LangCode`, `Marks`, `Count`, `RangeText`;
    - the leaf models: display, PYQ practice, freshness, the quality rubric with difficulty levels, generation profiles, pricing;
    - explicit dependencies `pydantic` and `pyyaml`, plus `types-pyyaml` (dev);
    - the fixture `tests/unit/exam_pack/fixtures/jee_main/pack.yaml`, which is the TDD example unchanged.
  - The owner wrote, with fixes supplied by Claude on request after two reviews:
    - `ScoringRule`: `correct > 0`, `wrong <= 0`, `unattempted` defaulting to `Decimal("0.0")`, `answer_format`, `tolerance >= 0`;
    - `SectionPart`, and `Section`, which takes both the JEE shape (`parts`) and the NEET shape (`count`) and requires exactly one of them;
    - `Pattern`, with `version` as a string, at least one section and at least one scoring entry;
    - `Stage`;
    - `ExamPack`.
  - Review lessons:
    - `default=` stores the given object as-is, so the defaults for `Display()` and `[]` use `default_factory=`;
    - `Decimal("0.0")` takes a string, never a float.

  Proved by (2026-12-08):
  - ruff, ruff format and mypy (strict) are clean;
  - the JEE fixture loads as `JEE_MAIN`, `PAPER_1`, version `2025`, 3 sections, with `unattempted` a `Decimal`;
  - a NEET-shape section `{subject: BIO, count: 90}` loads;
  - these are rejected with the right message: neither parts nor count, both, empty parts, `wrong: 1.0`, `tolerance: -1`, an unquoted `version: 2025`, a misspelt key, empty `scoring`.

- **Round 2: checks across fields (`ExamPack._consistent`), written requirements-first.** Each requirement below traces to FR-1 and will be proven in Round 4 by tests named after its ID (`test_req_ep_2xx_…`). All of them run after every field has passed its own Round 1 check.

  | ID | The loader shall… | Why |
  |---|---|---|
  | REQ-EP-201 | reject a value listed twice in `languages`, `question_types` or `subject_family_refs` (`<field>: X is listed twice`) | a duplicate is a copy-paste error |
  | REQ-EP-202 | reject two stages with the same code | results are stored per `stage_code` (F1.3) |
  | REQ-EP-203 | reject a pattern version listed twice in one stage, but allow the same version in different stages | RRB `CBT_1` and `CBT_2` both have `"2025"` |
  | REQ-EP-204 | reject `scoring` for a type missing from `question_types` | a sign of a typo in one of the two |
  | REQ-EP-205 | reject a section part whose type is missing from `question_types` | no question-type plugin is declared for it (F1.2) |
  | REQ-EP-206 | reject a type used in a pattern with no marks in that pattern, reported once per type | otherwise answers can't be scored (R-5) |
  | REQ-EP-207 | require exactly one `grounding_policy` and one `remediation` entry per subject used, and no others | X-7 and X-9; an extra entry is usually a typo |
  | REQ-EP-208 | apply the 207 rule to per-subject `freshness`, and allow `static` | X-10 |
  | REQ-EP-209 | reject a profile whose subject isn't in the pack, or whose question type is neither `*` nor declared | a profile that matches nothing leaves items with no verifier (X-5) |
  | REQ-EP-210 | reject `display.bilingual` with fewer than 2 *different* languages | X-11 |
  | REQ-EP-211 | report all problems in one error, each starting with its field path | one pass to fix a pack, and Round 3 turns each into `file: field: message` |

  - Claude wrote:
    - the requirements;
    - the helpers `_duplicates` and `_check_keys`;
    - the `subjects` property;
    - the validator frame that collects problems and raises them joined with `; `.
  - The owner wrote all three parts by hand. The first review found 7 bugs, and Claude supplied a tested fix script:
    - `_check_keys` was called with 2 of its 4 arguments, so every pack crashed;
    - a NEET-shape section crashed, because `sec.parts` is `None` (`or []`);
    - REQ-EP-206 was missing;
    - the `"*"` test compared the whole `question_types` list instead of `m.question_type`, so JEE's own Maths profile would have been rejected;
    - field-path typos `remidation` and `pattens`;
    - a generator was passed where a list is required (strict mypy);
    - the message wording didn't match the requirements.

  Proved by (2026-12-11):
  - ruff, ruff format and strict mypy are clean;
  - the JEE pack loads, with subjects `{CHE, MAT, PHY}`;
  - a pack with 9 faults gives the 9 required messages in one error;
  - each rule checked on its own:
    - 203: the same version in two stages is accepted; a duplicate in one stage is rejected;
    - 206: one message although 3 sections use the type;
    - 208: per-subject `freshness` missing `CHE` and `MAT` is rejected;
    - 209: a profile type `MATRIX` is rejected;
    - a NEET-shape section with `bilingual` and `[en, hi]` is accepted.

- **Round 3: the loader (`load_pack`, `PackError`), written requirements-first.** Each requirement traces to FR-1 and to the F1.1 outcome "errors name file and field". Round 4 will prove each one with a test named after its ID (`test_req_ep_3xx_…`).

  | ID | The loader shall… | Why |
  |---|---|---|
  | REQ-EP-301 | accept a pack directory (it reads `<dir>/pack.yaml`) or the `pack.yaml` path, and return a checked `ExamPack` | the seed CLI (F1.3) and the tests point at `exam_packs/<code>` |
  | REQ-EP-302 | report a missing file as `<file>: file not found` | the commonest mistake; a traceback would hide it |
  | REQ-EP-303 | report invalid YAML as `<file>: line N: <problem>`, with N counted from 1 | the author can go straight to the line |
  | REQ-EP-304 | reject a key repeated in one mapping: `line N: duplicate key 'k' (first on line M)` | plain PyYAML silently keeps the last value |
  | REQ-EP-305 | reject a file whose top level isn't a mapping, including an empty file: `must be a YAML mapping of key: value pairs, got <type>` | clearer than Pydantic's own message |
  | REQ-EP-306 | report schema errors one per line, as `<file>: <field path>: <message>`. The path is in YAML form (`stages[0].patterns[0]…`), and each Round 2 problem gets its own line. | the F1.1 outcome |
  | REQ-EP-307 | raise one exception type, `PackError`, with `.path` and `.problems` | callers catch one thing and read problems without parsing text |
  | REQ-EP-308 | read the file as UTF-8 only (`not UTF-8 text`); report any other read failure as `cannot read: <reason>` | Hindi text (X-11); Windows' default encoding would garble it |
  | REQ-EP-309 | build only plain data, never Python objects named by YAML tags | security: `!!python/object` could run code |

  - Claude wrote:
    - the requirements;
    - `PackError`;
    - `_UniqueKeyLoader`, a `SafeLoader` that refuses a repeated key;
    - `_field_path`;
    - the directory-or-file handling;
    - the `__init__.py` exports.
  - The owner wrote Parts A (read), B (parse) and C (validate) by hand, over several review passes. The fixes were:
    - specific `except` blocks instead of `except Exception`, and in the right order;
    - `PackError(shown, [...])` with 2 arguments, never `[{e}]`, which is a set;
    - `yaml.load` with our loader, not `safe_load`, which takes no `Loader=` and would drop the duplicate-key check;
    - `return` the validated pack, and raise with the `problems` list (mypy's "Missing return statement" had been used as the message);
    - the prefix `Value error, ` with a lowercase `e`, and splitting on `; `;
    - exact message wording;
    - `# noqa: S506`, because ruff can't see that the custom loader is safe.

  Proved by (2026-12-11):
  - ruff, ruff format and strict mypy are clean;
  - JEE loads from the directory and from the file;
  - 11 broken inputs each give the required message, with the original error kept as the cause:
    - a missing file, and a directory with no pack.yaml;
    - an unclosed `[`;
    - a duplicate key in block form and in `{x: 1, x: 2}` form;
    - an empty file, and a top-level list;
    - a binary file;
    - a `!!python/object` tag, which is refused;
    - `wrong: 1.0`, reported at its field path;
    - two Round 2 faults, reported as 2 lines.

- **Round 4: tests and fixtures (`tests/unit/exam_pack/`).** The owner decided on 2026-12-12 that from here on, Claude writes the test files and fixtures and the owner inspects them, while the owner keeps writing the development code. Round 1 came before requirements-first, so its rules were written up as requirements here, so that every F1.1 rule has an ID and a test:

  | ID | The schema shall… |
  |---|---|
  | REQ-EP-101 | reject an unknown or misspelt key |
  | REQ-EP-102 | make a loaded pack read-only |
  | REQ-EP-103 | keep marks as exact Decimals with at most 3 decimal places (`-0.333` stays exact; `-0.3333` is rejected) |
  | REQ-EP-104 | require `correct > 0`, `wrong <= 0` and `tolerance >= 0` |
  | REQ-EP-105 | require each section to have exactly one of `parts` and `count`, with `parts` not empty |
  | REQ-EP-106 | require the pattern version as a string (an unquoted `2025` is rejected) |
  | REQ-EP-107 | check the formats of exam, plugin and language codes |
  | REQ-EP-108 | accept both section shapes and packs with several stages |
  | REQ-EP-109 | reject a difficulty level whose minimum solve time is above its maximum |

  The tests themselves shall:
  - **(REQ-EP-401)** cover every REQ-EP ID, with tests named `test_req_ep_<id>_…`;
  - **(402)** make each broken pack from the JEE fixture with exactly one change;
  - **(403)** compare whole problem lists, so an unexpected extra problem also fails;
  - **(404)** cover a NEET-shaped pack (`count` sections, bilingual en+hi) and an RRB-shaped pack (two stages sharing version `"2025"`, `-0.333`, per-subject freshness). Both fixtures are labelled as illustrative shapes, not real packs.
  - Helpers:
    - `jee()` gives an editable copy of the JEE pack;
    - `pattern()` gives its first pattern;
    - `write()` and `write_raw()` save a pack;
    - `problems()` expects a `PackError` and returns its problems;
    - `problems_of()` makes one change to a JEE copy and returns the problems.

  Proved by (2026-12-12):
  - `uv run pytest -q -p no:cacheprovider tests/unit/exam_pack` gives **37 passed** in about 1.5 s;
  - ruff, ruff format and strict mypy are clean on the test file;
  - each of 4 deliberate breaks in the loader made the matching tests fail:
    - a changed "file not found" message;
    - line numbers counted from 0;
    - the `Value error, ` prefix left on;
    - plain `SafeLoader`, which lets duplicate keys through.
  - **Open, for the independent review:** CI (`ci.yml`) runs only `tests/smoke`, so these unit tests run through the F1.1 `unit` gate but not on GitHub. Changing that is outside F1.1's scope.

- **Independent review 1 (2026-12-12, at `2bbf78f`, after the gates passed):** no blockers, 7 should-fix items and 5 nits. Every finding was reproduced by running it, and Claude re-ran the 4 most serious. The owner approved fixing 1–7 and 11 now; 8–10 go to the backlog:
  - 8: other likely mistakes to reject, such as duplicate profile matches, a subject in two sections, or a type twice in one section;
  - 9: cleaner error paths for union fields and dict keys;
  - 10: YAML error context, e.g. "found duplicate anchor".

  The test gaps from item 12 that weren't fixed this round (tests 201 and 207 each make more than one change; nothing yet for BOM, tabs or a mark of 1000), and CI running unit tests, go to the backlog too.

- **Round 5: fixes from the review, written requirements-first.** Claude wrote the 14 tests first, and they failed against the Round 4 code.

  | ID | The loader shall… | Review item |
  |---|---|---|
  | REQ-EP-110 | make a loaded pack read-only all the way down: lists are tuples (`Frozen[X]`), maps refuse assignment (`FrozenMap[K, V]`, a read-only view), and `model_dump()` still gives plain dicts | 5 |
  | REQ-EP-111 | never quietly convert a wrong type: counts are strict ints, flags are strict bools, marks and prices are numbers and never text (`Number`) | 6 |
  | REQ-EP-112 | reject values outside their limits: `wrong <= unattempted < correct`; answer range min <= max; concepts/steps/traps >= 0, with ranges written low to high; `initial_elo` > 0; no blank `version` | 7 |
  | REQ-EP-212 | in a pattern with a count-only section, require marks for every declared question type | 4 |
  | REQ-EP-310 | turn any YAML error into a PackError, including a character YAML doesn't allow, reported with its line | 1 |
  | REQ-EP-311 | report YAML nested too deeply as `nested too deeply` instead of crashing with RecursionError | 2 |
  | REQ-EP-312 | accept YAML merge keys (`<<: *anchor`); a block's own keys may override merged ones, and duplicates among its own keys are still caught | 3 |
  | REQ-EP-313 | report an unusable path (e.g. one with a null character) as `cannot read: …` | 11 |

  - Claude wrote:
    - the tests;
    - the merge-key fix in `_UniqueKeyLoader`;
    - the shared types `Number`, `Count` (now strict), `RangeText` (now checks low <= high), `Small`, `Frozen` and `FrozenMap`;
    - at the owner's request, the field changes in `schema.py` after reviewing the owner's attempt. That attempt used `PlainSerializer(FrozenMap)` instead of `dict`; `= Field()`, which made two optional fields required; `default_factory=FrozenMap`, which isn't callable; and `Frozen` on lists that are built up inside functions.
  - The owner wrote the three new `except` blocks in `loader.py`. `ValueError` is caught after `UnicodeDecodeError`, which is a subclass of it.
  - Claude removed the Round 3 `YOUR PART` instruction comments.
  - Lesson: Pydantic's `frozen=True` only stops a field being replaced, not changes to the list or dict inside it. Any model that is loaded once and shared, such as the F1.2 registry, uses `Frozen` and `FrozenMap` from the start, with a test that tries to change a nested value.

  Proved by (2026-12-12):
  - **51 passed**;
  - ruff, ruff format and strict mypy (`packages`, `apps/api` and the test file) are clean;
  - the 14 new tests failed against the Round 4 code before the fixes.

- **Independent review 2 (2026-12-12, at `dde67c2`; both gates passed after a stray repo-root `.mypy_cache/` was deleted):** no blockers, 3 should-fix items and 5 nits, all reproduced, and Claude re-ran the 3 should-fix items. All 8 Round 5 fixes held up, including variations the tests don't cover. But two of Claude's Round 5 type designs broke things F1.3 needs:
  1. `FrozenMap` used `MappingProxyType`, which can't be pickled, so pickling, deep-copying or `model_copy(deep=True)` a pack failed.
  2. `Number` refused text everywhere, including Pydantic's own JSON, which writes Decimals as `"4.0"`, so a pack saved as JSON couldn't be loaded back. F1.3 stores patterns as JSON (`config_jsonb`).
  3. Older than Round 5: PyYAML raises plain Python errors for some values (the date `2024-02-30`, `!!int abc`, a 5000-digit number), and they escaped as non-PackErrors.

  The nits:
  - 4: a longer error path for the freshness map, which goes to backlog item 9;
  - 5: a blank `name` or `conducting_body` loaded;
  - 6: `traps: "3"` loaded as text;
  - 7: `load_pack("CON")` hung on Windows, waiting for console input;
  - 8: test gaps: copy, pickle and JSON; no case showing a parts-only pattern doesn't need marks for unused types; nothing for `unattempted` below `wrong`.

  The owner approved fixing 1–3 and 5–8 and asked Claude to make all the changes this round, development code included.

- **Round 6: fixes from review 2.** The tests were written first: 13 failed against `dde67c2`. The 2 that already passed guard behaviour that was already right.

  | ID | The loader shall… | Review 2 item |
  |---|---|---|
  | REQ-EP-110 (extended) | keep the per-subject freshness map read-only too, refusing every changing method (`clear`, `pop`, `popitem`, `update`, `setdefault`, `\|=`) | 1, 8 |
  | REQ-EP-113 (new) | keep a pack unchanged through pickle, `deepcopy`, `model_copy(deep=True)` and a JSON dump and reload; write marks to JSON as numbers, so `-0.333` comes back exact; keep copies read-only | 1, 2 |
  | REQ-EP-112 (extended) | reject `unattempted` below `wrong` (equal is allowed), a blank `name` or `conducting_body`, and a single number written as range text (`"3"`) | 5, 6, 8 |
  | REQ-EP-212 (extended) | not ask a parts-only pattern for marks for declared types it doesn't use | 8 |
  | REQ-EP-310 (extended) | report bad YAML values (an impossible date, `!!int abc`, `!!bool maybe`) as `bad YAML value: …` | 3 |
  | REQ-EP-314 (new) | report a path that exists but isn't a file (a folder, or a device like `CON`) as `not a file`, without reading it | 7 |

  - Changes:
    - `FrozenDict`, a `dict` subclass whose changing methods raise `TypeError` and whose `__reduce__` rebuilds it in one step, so it pickles, replaces `MappingProxyType`;
    - `Number` is written to JSON as a number;
    - a shared `Text` type (stripped, non-blank) for `name`, `conducting_body` and `version`;
    - `RangeText` now requires `-` or `+`;
    - the loader checks `exists() and not is_file()` before reading, and catches `ValueError`, `TypeError`, `KeyError` and `AttributeError` from parsing.
  - The `CON` test runs `load_pack` in a daemon thread with a 5 s limit, because the first version hung the whole run against the unfixed code. A regression now fails instead of hanging. It runs on Windows only.

  Proved by (2026-12-12):
  - **66 passed**;
  - ruff, ruff format and strict mypy (`packages`, `apps/api` and the test file) are clean;
  - all 6 ways of changing a loaded map are refused;
  - the prototype in scratch and the repo code are identical.

- **Independent review 3 (2026-12-12, at `7a99652`, gates passed):** no blockers, 1 should-fix item and 5 nits, all reproduced, and Claude re-ran the should-fix item. All 7 Round 6 fixes held up. The checks included:
  - pickle at every protocol (0–5);
  - copies stay read-only;
  - every 7th 3-decimal mark from −999.999 to 999.999 (about 286,000 values) survives JSON exactly;
  - 8 Windows device names give `not a file` without hanging;
  - against the old code, the `CON` test fails after 5 s.

  Findings:
  1. **Should-fix:** `answer_constraints.range` had no digit limit, so a huge bound changed in JSON (`…993` came back as `…992`), and a 400-digit one was written as `null` and couldn't be loaded back.
  2. The catch-all for bad YAML values would also report a bug in our own loader as "bad YAML value", and some messages were unclear.
  3. `FrozenDict` could be refilled through `fd.__init__({...})`, and attributes could be added to it.
  4. The read-only test covered 3 of the changing methods, while the Round 6 log claimed all 6 were proven. That claim rested on a manual check, not a test.
  5. A blank stage `name` loaded.
  6. Odd paths gave odd messages: a `pack.yaml` that is a folder, passed directly; a symlink loop.

  The owner approved fixing 1–5 now (6 goes to the backlog) and asked Claude to make all the changes.

- **Round 7: fixes from review 3.** The tests were written first: 6 failed against `7a99652`, one per fix.

  | ID | The loader shall… | Review 3 item |
  |---|---|---|
  | REQ-EP-110 (extended) | refuse all 9 ways of changing a loaded map (`[]=`, `del`, `clear`, `pop`, `popitem`, `setdefault`, `update`, `\|=`, `__init__`), on deep copies too, and refuse new attributes | 3, 4 |
  | REQ-EP-112 (extended) | reject a blank stage `name` | 5 |
  | REQ-EP-113 (extended) | limit answer-range bounds to 12 digits with 3 decimals (up to 999,999,999.999), so every allowed value survives JSON exactly and a longer one is rejected at load | 1 |
  | REQ-EP-310 (extended) | report a value error as `bad YAML value` only when it came from inside PyYAML; an error from our own code is re-raised unchanged. A bad `!!bool` reads `unknown value 'maybe'`. | 2 |

  - Changes:
    - `FrozenDict` has `__slots__ = ("_sealed",)`, and its `__init__` refuses once the map is built. Pydantic builds it through `_freeze()`, because a class with its own `__init__` can't be used directly as a validator.
    - A new type, `RangeBound`.
    - `_raised_by_yaml()` checks that the error's last traceback frame is inside the `yaml` package.
    - `Stage.name` is now `Text | None`.
  - Deliberate tampering is still possible, e.g. calling `dict.__setitem__(fd, …)` directly. That is accepted, the same as `object.__setattr__` on a frozen Pydantic model: the aim is to stop accidental changes.

  Proved by (2026-12-12):
  - **79 passed**;
  - ruff, ruff format and strict mypy (`packages`, `apps/api` and the test file) are clean;
  - the repo code is identical to the scratch prototype.

- **Independent review 4 (2026-12-12, at `2fbcfdc`, gates passed). The reviewer's verdict: approve once item 1 is fixed.** All 5 Round 7 fixes held up:
  - every real JEE, NEET and RRB answer range fits;
  - about 20 kinds of bad YAML give a PackError, while bugs in our own code are re-raised;
  - copy, pickle (protocols 0–5) and JSON keep every map equal and read-only.

  Findings:
  1. **Should-fix, older than Round 7:** `!!int ""` raised a bare `IndexError`, and a huge base-60 float raised `OverflowError`, because the `except` listed only 4 error types.
  2. If our code ever passed a wrong argument *into* PyYAML, the error would be called "bad YAML value". That's a limit of checking where an error was raised.
  3. The seal can be undone through the private `_sealed` slot.
  4. Older than Round 7: `integer_only: true` with a decimal range loaded.
  5. The range test didn't cover just past the limit (`1_000_000_000`) or 4 decimal places.

  The owner approved fixing 1, 2, 4 and 5 and leaving 3, which is deliberate tampering, the same as calling `dict` methods directly, and asked Claude to make all the changes.

- **Round 8: fixes from review 4.** The tests were written first. The 3 for items 1 and 4 failed against `2fbcfdc`; the 3 boundary tests for item 5 passed already, pinning behaviour that was already correct.

  | ID | The loader shall… | Review 4 item |
  |---|---|---|
  | REQ-EP-310 (extended) | turn any error raised inside PyYAML into a PackError (`bad YAML value: …`), e.g. `!!int ""` or a huge base-60 float, and re-raise errors from our own code | 1, 2 |
  | REQ-EP-113 (extended) | reject answer bounds just past the limit with the specific reason: more than 9 digits before the point, more than 3 decimals, or more than 12 digits | 5 |
  | REQ-EP-112 (extended) | require whole-number range bounds when `integer_only` is true (decimals are fine when it is false) | 4 |

  - Changes:
    - the value-error `except` now catches `Exception`, guarded by `_raised_by_yaml()`;
    - the not-a-mapping check moved out of the `try`, so the broad `except` never sees our own PackError;
    - the `_raised_by_yaml()` docstring states its limit;
    - `AnswerConstraints` checks whole-number bounds when `integer_only` is set.
  - The new check correctly rejected one Round 7 test, which had put a decimal bound into JEE's `integer_only` profile. That test now sets a range without `integer_only`.

  Proved by (2026-12-12):
  - **85 passed**;
  - ruff, ruff format and strict mypy (`packages`, `apps/api` and the test file) are clean;
  - the repo code is identical to the scratch prototype.

- **Independent review 5 (2026-12-12, at `330ba53`, gates passed). The reviewer's verdict: approve with fixes.** 5,814 unusual YAML inputs were tried, and only one kind still crashed:
  1. **Should-fix:** `code: !!set [a]` raised a raw `TypeError`. Claude's `_UniqueKeyLoader.construct_mapping` looped over a node that wasn't a mapping.
  2. Two Round 8 tests pinned CPython's own error wording.
  3. `integer_only` with `[5.5, 1]` reported only the first of its two problems.

  The owner approved fixing all three, with Claude making the changes, and closing F1.1 with the gates plus Claude's own check instead of a sixth review pass.

- **Round 9: fixes from review 5.** The tests were written first: 5 failed against `330ba53`.

  | ID | The loader shall… | Review 5 item |
  |---|---|---|
  | REQ-EP-310 (extended) | report a YAML tag that needs a mapping but got something else (`!!set [a]`, `!!map x`) as `line N: expected a mapping node, but found …`, and still catch duplicates inside a `!!set` | 1 |
  | REQ-EP-310 (test changed) | check only the `bad YAML value: ` prefix, not Python's own wording after it | 2 |
  | REQ-EP-112 (extended) | report every answer-range problem at once (backwards *and* not whole) | 3 |
  | REQ-EP-315 (new) | for any text in `pack.yaml`, return an ExamPack or raise PackError; nothing else escapes. Proved by a generated test: every YAML tag on 14 value shapes (238 inputs), plus 300 seeded random edits of each of the 3 fixtures (1,138 inputs in all) | 1 |

  - Changes:
    - `construct_mapping` hands any node that isn't a mapping to PyYAML;
    - `AnswerConstraints` collects its problems and joins them with `"; "`;
    - the loader splits our own `"; "`-joined messages at any field path, not only the top level.
  - The new generated test found more than the reviewer did: `!!map x`, and random edits of all three fixtures, crashed the same way. Against `330ba53` it finds 16 crashes (14 in the tag table, 2 in the random edits). It takes about 13 s.

  Proved by (2026-12-12):
  - **91 passed**;
  - ruff, ruff format and strict mypy (`packages/core/exam_pack` and the test file) are clean;
  - the repo code is identical to the scratch prototype.

- **Retrospective: why F1.1 needed 5 reviews and 9 rounds, and what changes (owner's direction, 2026-12-12).** The five reviews found 34 problems. Each review sampled the code in a different way, and each round fixed the *examples* it was given instead of the *category* behind them. Example: review 2 found 3 kinds of PyYAML error; Round 6 caught exactly those 4 exception types; review 4 found 2 more; review 5 found `!!set`. These are the reasons:
  1. **No low-level design before code.** Round 1 started from the TDD example. Nobody listed, for each input, everything that could go wrong.
  2. **Downstream needs came late.** F1.3 stores packs as JSON and workers pickle them. That was only discovered in review 2, which broke two types Claude had designed in Round 5 (`MappingProxyType` and `Number`).
  3. **Tests were hand-picked,** so they only proved what someone had already thought of. The one generated test, added in Round 9, beat five hand reviews at this.
  4. **Reviews had no checklist and came after the code,** which is when each fix is most expensive, and each fix opened new places for bugs. Review 5's finding was in code Claude wrote in Round 5.

  **Process from F1.2 on**, set out in [`docs/lld/TEMPLATE.md`](lld/TEMPLATE.md):
  1. The LLD is written first: where the feature sits in the HLD and who uses its output; components with one job each; every field with its type and limits; a failure-mode catalogue that runs 8 fixed categories (A–H) over every input boundary; the error contract; and the test plan, including generated tests.
  2. One design review of the LLD against the checklist, then owner approval, then code.
  3. After the code: one full review against the same checklist, with generated tests, and every finding fixed in **one** round, then validation and a report. **Target: at most one fix round per feature.**
  4. **Learning loop:** a finding that fits no category adds a new category to the template.

  **Evidence:**
  - All 34 F1.1 findings fit the 8 categories. The template lists each finding's ID against its category, so the checklist, applied before coding, would have raised every one.
  - REQ-EP-315 permanently guards the category that produced the most findings (A, 8 of 34).
  - Each feature's log entry from now on records findings caught in design versus after code, and the number of fix rounds, so the claim can be checked feature by feature, starting with F1.2.

- **F1.1 complete (2026-12-12, at `d1c05e6`).**
  - The `unit` gate passed (91 tests) and so did `clean-tree`.
  - The owner approved the `independent-review` gate.
  - Genesis `task complete` recorded it.
  - Totals: 9 rounds, 5 independent reviews and 34 findings. The owner decided on each finding: it was either fixed or moved to the backlog listed below.
  - Backlog carried forward:
    - other likely mistakes to reject: duplicate profile matches, a subject in two sections, a type twice in one section;
    - more readable error paths for union fields, dict keys and the freshness map;
    - YAML error context, e.g. "found duplicate anchor";
    - odd-path messages: a `pack.yaml` that is a folder passed directly, and a symlink loop;
    - test gaps: tests 201 and 207 each make more than one change, and nothing yet for a BOM, tabs or a mark of 1000;
    - CI running the unit tests.
  - Accepted risk: deliberate tampering through `_sealed` or `dict` methods.
  - Next: F1.2 starts with `docs/lld/F1.2.md`, under the new process. No code until the owner approves the LLD.

---

## Glossary

| Term | Meaning |
|---|---|
| **Genesis** | The project tool that keeps the spec, the task plan and the proof that each task is done, all inside the repo. |
| **Gate** | A check a task must pass before it counts as done, e.g. "doctor says ok" or "the website builds". |
| **Evidence** | The saved result of a gate. It is tied to a fingerprint of the repo, so any file change makes it stale and the gate must be re-run. |
| **Slice** | A stage of delivery that takes one feature all the way to production (S0 foundation, S1 exam setup, S2 question generation …). |
| **PATH** | The list of folders your computer searches when you type a program's name. New installs are only seen by terminals started afterwards. |
| **CI** | Continuous Integration: automatic checks that run on GitHub's servers every time code is pushed. |
| **winget** | Windows' built-in command-line app installer. |
| **uv** | A fast tool that installs Python itself and the project's Python packages. |
| **SOPS / age** | SOPS encrypts the values in a config file. age is the key pair it uses: the public key can only lock, the private key (`keys.txt`) unlocks. |
| **NetworkPolicy** | A firewall rule for pods. Once a policy selects a pod, that pod only gets the traffic some policy allows. |
