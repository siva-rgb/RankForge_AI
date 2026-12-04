# Object storage (F0.6): assets, corpus-restricted (access-logged), backups (off-cluster), plus their access-log bucket.
terraform {
  required_providers {
    google = { source = "hashicorp/google", version = ">= 6.0, < 8.0" }
  }
}

locals {
  prefix = "${var.project_id}-${var.env}"
  # Every bucket this module knows: should old versions be kept, and should every access be logged?
  all = {
    assets              = { versioned = false, logged = false }
    "corpus-restricted" = { versioned = true, logged = true }
    backups             = { versioned = true, logged = false }
  }
  # Only the ones asked for in var.buckets.
  buckets    = { for k, v in local.all : k => v if contains(var.buckets, k) }
  any_logged = anytrue([for v in values(local.buckets) : v.logged])
}

# Receives the access logs of logged buckets; only created when a chosen bucket is logged. Logs are deleted after 90 days.
resource "google_storage_bucket" "logs" {
  count                       = local.any_logged ? 1 : 0
  name                        = "${local.prefix}-logs"
  location                    = var.location
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = var.force_destroy

  lifecycle_rule {
    condition { age = 90 }
    action { type = "Delete" }
  }
}

# Google's log writer must be allowed to put log files into the logs bucket.
resource "google_storage_bucket_iam_member" "log_writer" {
  count  = local.any_logged ? 1 : 0
  bucket = google_storage_bucket.logs[0].name
  role   = "roles/storage.objectCreator"
  member = "group:cloud-storage-analytics@google.com"
}

resource "google_storage_bucket" "bucket" {
  for_each                    = local.buckets
  name                        = "${local.prefix}-${each.key}"
  location                    = var.location
  uniform_bucket_level_access = true       # permissions per bucket, never per file
  public_access_prevention    = "enforced" # can never be made public by accident
  force_destroy               = var.force_destroy

  versioning {
    enabled = each.value.versioned
  }

  # Deleted files (and deleted old versions) stay recoverable for 7 days. Even a leaked writer key
  # with objectAdmin cannot remove them sooner. This is Google's default, written here so it can't
  # silently change; storage.sh checks it.
  soft_delete_policy {
    retention_duration_seconds = 604800
  }

  # Versioned buckets: delete old (noncurrent) versions after var.noncurrent_days, so deleted
  # backups stop being billed and the bucket can't grow forever.
  dynamic "lifecycle_rule" {
    for_each = each.value.versioned ? [1] : []
    content {
      condition {
        days_since_noncurrent_time = var.noncurrent_days
        with_state                 = "ARCHIVED"
      }
      action { type = "Delete" }
    }
  }

  # Only for buckets marked logged = true: write an access log into the logs bucket.
  dynamic "logging" {
    for_each = each.value.logged ? [1] : []
    content {
      log_bucket        = google_storage_bucket.logs[0].name
      log_object_prefix = each.key
    }
  }

  depends_on = [google_storage_bucket_iam_member.log_writer]
}

# Identity Postgres (CloudNativePG + Barman Cloud) uses to write backups. Only exists when backups is chosen.
resource "google_service_account" "backups" {
  count        = contains(var.buckets, "backups") ? 1 : 0
  account_id   = "rf-${var.env}-backups"
  display_name = "RankForge ${var.env} Postgres backups"
}
# The backups SA may read, write and delete files in the backups bucket, and nothing else.
resource "google_storage_bucket_iam_member" "backups_writer" {
  count  = contains(var.buckets, "backups") ? 1 : 0
  bucket = google_storage_bucket.bucket["backups"].name
  role   = "roles/storage.objectAdmin"
  member = google_service_account.backups[0].member
}

# Barman checks the bucket exists before writing (storage.buckets.get), which objectAdmin doesn't include.
# legacyBucketReader adds only "see this bucket and list its files", on this bucket only.
resource "google_storage_bucket_iam_member" "backups_bucket_reader" {
  count  = contains(var.buckets, "backups") ? 1 : 0
  bucket = google_storage_bucket.bucket["backups"].name
  role   = "roles/storage.legacyBucketReader"
  member = google_service_account.backups[0].member
}
