# C-BRAND evidence

## Decision
No domain is registered yet. Brand name stays "RankForge AI" (working name). Until after closed beta, each environment uses a free temporary hostname derived from its static IP through sslip.io (for example 203-0-113-10.sslip.io), with Let's Encrypt certificates via HTTP-01, so no DNS provider is needed. The real domain is registered and DNS delegated after beta, before public launch; switching changes only the Helm host values and the certificate issuer config (DEC-TEMP-DOMAIN).

## Date
2026-11-29

## Evidence location
No registrar or DNS account exists yet. Hostnames are computed from Terraform outputs (ingress_ip) of each environment.
