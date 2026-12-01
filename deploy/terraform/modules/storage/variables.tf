variable "project_id" { type = string }

variable "env" {
  type        = string
  description = "dev, staging or prod; part of every bucket name."
}

variable "location" {
  type        = string
  description = "GCS region. India (asia-south1) for anything holding real data (NFR-5)."
}

variable "force_destroy" {
  type        = bool
  default     = false
  description = "Allow terraform destroy to delete non-empty buckets. Only for dev."
}

variable "buckets" {
  type        = set(string)
  default     = ["assets", "corpus-restricted", "backups"]
  description = "Which buckets to create (DEC-BUCKETS-LATER: dev creates only backups for now)."

  validation {
    condition     = alltrue([for b in var.buckets : contains(["assets", "corpus-restricted", "backups"], b)])
    error_message = "buckets may only contain assets, corpus-restricted and backups."
  }
}

variable "noncurrent_days" {
  type        = number
  default     = 30
  description = "Days to keep old versions of files in versioned buckets before deleting them."
}