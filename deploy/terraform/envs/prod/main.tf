# Production: asia-south1 (Mumbai) so student data stays in India (SPEC NFR-5); never spot.
#   terraform -chdir=deploy/terraform/envs/prod init -backend-config="bucket=<project>-tfstate"
# Applied only from CI on main, after manual approval of the "production" GitHub environment.
terraform {
  required_version = ">= 1.9"
  required_providers {
    google = { source = "hashicorp/google", version = ">= 6.0, < 8.0" }
  }
  backend "gcs" {
    prefix = "envs/prod"
  }
}

variable "project_id" { type = string }

provider "google" {
  project = var.project_id
  region  = "asia-south1"
}

module "cluster" {
  source      = "../../modules/cluster/gcp_k3s"
  env         = "prod"
  region      = "asia-south1"
  zone        = "asia-south1-a"
  spot        = false
  subnet_cidr = "10.20.0.0/24"
}

output "ingress_ip" { value = module.cluster.ingress_ip }

output "instance_name" { value = module.cluster.instance_name }

output "zone" { value = module.cluster.zone }
