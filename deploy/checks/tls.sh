#!/usr/bin/env bash
# TLS check (F0.4): the environment serves valid HTTPS, exactly as a browser sees it.
#   bash deploy/checks/tls.sh staging|prod
# Read only: takes the hostname from Terraform state, then checks from the outside that
#   1. the certificate verifies against the system trust store (curl, no -k), for that hostname;
#   2. it is a real Let's Encrypt certificate (not the ACME staging CA, not self-signed);
#   3. it is valid for at least 14 more days (cert-manager renews 30 days before expiry);
#   4. plain HTTP redirects to HTTPS.
set -euo pipefail

ENV="${1:-}"
case "$ENV" in staging|prod) ;; *) echo "usage: tls.sh staging|prod" >&2; exit 2;; esac
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
# shellcheck source=deploy/lib/remote.sh
. "$ROOT/deploy/lib/remote.sh"
env_outputs "$ENV"
fail() { echo "tls.sh: FAIL ($ENV, $HOST): $*" >&2; exit 1; }

c=(-sS --max-time 20)
# Windows curl (Schannel) fails hard when a revocation server is unreachable; treat that as best-effort.
v="$(curl -V)"; case "$v" in *[Ss]channel*) c+=(--ssl-revoke-best-effort);; esac
# TLS only: any HTTP status counts (the app itself is checked by smoke.sh); the handshake must verify.
code="$(curl "${c[@]}" -o /dev/null -w '%{http_code}' "https://$HOST/")" \
  || fail "HTTPS does not verify (curl error above)"
[ "$code" != 000 ] || fail "no HTTPS response"

# Connect by hostname (as curl and browsers do), not by the Terraform IP.
cert="$(openssl s_client -connect "$HOST:443" -servername "$HOST" </dev/null 2>/dev/null | openssl x509 2>/dev/null)" \
  || fail "could not read the served certificate"
issuer="$(printf '%s\n' "$cert" | openssl x509 -noout -issuer)"
case "$issuer" in
  *STAGING*|*Fake*|*"(STAGING)"*) fail "certificate is from the Let's Encrypt staging CA: $issuer";;
  *"Let's Encrypt"*) ;;
  *) fail "unexpected issuer: $issuer";;
esac
printf '%s\n' "$cert" | openssl x509 -noout -checkend $((14*24*3600)) >/dev/null \
  || fail "certificate expires within 14 days"

loc="$(curl "${c[@]}" -o /dev/null -w '%{http_code} %{redirect_url}' "http://$HOST/")"
case "$loc" in 30[1278]" https://$HOST"*) ;; *) fail "HTTP does not redirect to HTTPS (got: $loc)";; esac

echo "tls.sh: ok ($ENV: https://$HOST, $issuer, HTTP->HTTPS redirect)"
