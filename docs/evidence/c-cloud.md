# C-CLOUD evidence

## Decision
Cloud provider: Google Cloud (GCP); GCP project created. No billing until Cloud go-live (target June 2027, before closed beta); until then all development runs on the local k3d cluster (DEC-LOCAL-FIRST). At go-live: production in asia-south1 (Mumbai) so real student data stays in India (SPEC NFR-5); staging in a US region with synthetic data only (DEC-CLOUD-GCP).

## Date
2026-11-28

## Evidence location
Owner's GCP console; project ID kept in the owner's private store, not in git.
