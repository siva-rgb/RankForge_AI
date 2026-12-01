# Dev: storage only (DEC-LOCAL-DEV). Buckets in Mumbai, used by the local k3d cluster.
#   terraform -chdir=deploy/terraform/envs/dev init -backend-config="bucket=<project>-tfstate"
terraform {
  required_version = ">= 1.9"
  required_providers {
    google = { source = "hashicorp/google", version = ">= 6.0, < 8.0" }
  }
  backend "gcs" {
    prefix = "envs/dev"
  }
}

variable "project_id" { type = string }

provider "google" {
  project = var.project_id
  region  = "asia-south1"
}

module "storage" {
  source        = "../../modules/storage"
  project_id    = var.project_id
  env           = "dev"
  location      = "asia-south1"
  force_destroy = true # dev only: lets `terraform destroy` remove buckets that still hold files
}

# YOUR PART: two outputs that pass the module's outputs through.
#   output "buckets"     -> the module's bucket_names
#   output "logs_bucket" -> the module's logs_bucket
# Hint: a module's output is read as module.<module name>.<output name>

output "buckets" { value = module.storage.bucket_names }

output "logs_bucket" { value = module.storage.logs_bucket }