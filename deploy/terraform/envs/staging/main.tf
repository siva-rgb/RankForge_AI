# Staging: US region, spot VM, synthetic data only (DEC-CLOUD-GCP).
# State lives in the remote bucket created by bootstrap/:
#   terraform -chdir=deploy/terraform/envs/staging init -backend-config="bucket=<project>-tfstate"
# deploy/checks/rebuild.sh reuses this root as the throwaway "ephemeral" environment
# (env=ephemeral, backend prefix envs/ephemeral), so staging itself is never rebuilt by a check.
terraform {
  required_version = ">= 1.9"
  required_providers {
    google = { source = "hashicorp/google", version = ">= 6.0, < 8.0" }
  }
  backend "gcs" {
    prefix = "envs/staging"
  }
}

variable "project_id" { type = string }

variable "env" {
  type        = string
  default     = "staging"
  description = "Overridden to 'ephemeral' only by deploy/checks/rebuild.sh."
}

provider "google" {
  project = var.project_id
  region  = "us-central1"
}

module "cluster" {
  source      = "../../modules/cluster/gcp_k3s"
  env         = var.env
  region      = "us-central1"
  zone        = "us-central1-a"
  spot        = true
  subnet_cidr = "10.10.0.0/24"
}

output "ingress_ip" { value = module.cluster.ingress_ip }

output "instance_name" { value = module.cluster.instance_name }

output "zone" { value = module.cluster.zone }
