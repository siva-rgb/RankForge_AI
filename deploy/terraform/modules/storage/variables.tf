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