# Object storage (F0.6): assets, corpus-restricted (access-logged), backups (off-cluster), plus their access-log bucket.
terraform {
  required_providers {
    google = { source = "hashicorp/google", version = ">= 6.0, < 8.0" }
  }
}

locals {
  prefix = "${var.project_id}-${var.env}"
  # One entry per bucket: should old versions be kept, and should every access be logged?
  buckets = {
    assets              = { versioned = false, logged = false }
    "corpus-restricted" = { versioned = true, logged = true }
    backups             = { versioned = true, logged = false }
  }
}

# Receives the access logs of logged buckets. Logs are deleted after 90 days.
resource "google_storage_bucket" "logs" {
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
  bucket = google_storage_bucket.logs.name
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

  # Only for buckets marked logged = true: write an access log into the logs bucket.
  dynamic "logging" {
    for_each = each.value.logged ? [1] : []
    content {
      log_bucket        = google_storage_bucket.logs.name
      log_object_prefix = each.key
    }
  }

  depends_on = [google_storage_bucket_iam_member.log_writer]
}