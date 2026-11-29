# Terraform (GCP)

| Root | What it creates | State |
|---|---|---|
| `bootstrap/` | APIs + the remote-state bucket `<project>-tfstate` (versioned, private, India region) | Local file, run once by a human |
| `envs/staging/` | VPC, firewall, static IP, one **spot** e2-medium VM with k3s, in `us-central1` (synthetic data only) | `gs://<project>-tfstate/envs/staging` |
| `envs/prod/` | The same, **standard** VM, in `asia-south1` Mumbai (student data stays in India) | `gs://<project>-tfstate/envs/prod` |
| `modules/cluster/gcp_k3s/` | The shared module both environments use | — |

Admin access (SSH and the Kubernetes API) is reachable only through Google IAP, never open to the internet. Only ports 80/443 are public.

## Order of use
1. **Validate locally (free):** this is what the F0.3 `tf-validate` and `tf-fmt` gates run.
2. **Bootstrap once:**
   ```bash
   export TF_DATA_DIR="$TMPDIR/rankforge-tf-bootstrap-apply"
   terraform -chdir=deploy/terraform/bootstrap init
   terraform -chdir=deploy/terraform/bootstrap apply -var project_id=<project> -state="$HOME/.config/rankforge/bootstrap.tfstate"
   ```
   The `-state` path keeps the bootstrap state out of the repo.
3. **Rebuild check:** `bash deploy/checks/rebuild.sh ephemeral` creates a throwaway copy of staging, waits for k3s, and destroys it (a few rupees).
4. **Staging / prod:** applied from CI on `main` after manual approval (`.github/workflows/terraform.yml`), once GCP access for CI is configured.

## Tips
- Set `TF_PLUGIN_CACHE_DIR="$HOME/.cache/rankforge/tf-plugins"` in `~/.bashrc`. The Google provider is then downloaded once, not per root, which helps on flaky connections.
- `.terraform.lock.hcl` is committed for each root. Never commit `*.tfstate` or `.terraform/`.
