# C-CLOUD evidence

## Decision
Cloud provider: Google Cloud (GCP). Production in asia-south1 (Mumbai): all real student data, backups and buckets stay in India (SPEC NFR-5). Staging in a US region for lower cost; staging holds synthetic/test data only. Recorded as Genesis decision DEC-CLOUD-GCP.

## Date
2026-11-28

## Evidence location
Owner's GCP console: billing account and project IDs (rankforge-staging, rankforge-prod) recorded in the owner's private store, not in git.
