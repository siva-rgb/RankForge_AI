# C-CLOUD evidence

## Decision
Cloud provider: Google Cloud (GCP); GCP project created. Each feature is built and tested on the local k3d cluster first, then promoted to GCP as soon as it is finished (DEC-LOCAL-THEN-GCP). Production in asia-south1 (Mumbai) so real student data stays in India (SPEC NFR-5); staging in a US region with synthetic data only (DEC-CLOUD-GCP). Billing is enabled on the project (verified 2026-11-29); the owner has Editor access; gcloud uses a dedicated "rankforge" configuration and ADC quota project. A budget alert is required before the first promotion (F0.3).

## Date
2026-11-28

## Evidence location
Owner's GCP console; project ID and billing account kept in the owner's private store, not in git.
