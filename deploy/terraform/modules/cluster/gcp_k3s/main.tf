# GCP cluster module: one VM running k3s (the same distribution as local k3d), its own VPC,
# a static IP and firewall rules. SSH and the Kubernetes API are reachable only through IAP.
terraform {
  required_providers {
    google = { source = "hashicorp/google", version = ">= 6.0, < 8.0" }
  }
}

locals {
  name     = "rankforge-${var.env}"
  iap_cidr = "35.235.240.0/20" # Google IAP TCP-forwarding range
  labels   = { app = "rankforge", env = var.env, managed-by = "terraform" }
}

resource "google_compute_network" "vpc" {
  name                    = local.name
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "nodes" {
  name                     = "${local.name}-nodes"
  network                  = google_compute_network.vpc.id
  region                   = var.region
  ip_cidr_range            = var.subnet_cidr
  private_ip_google_access = true
}

resource "google_compute_firewall" "web" {
  name          = "${local.name}-web"
  network       = google_compute_network.vpc.id
  direction     = "INGRESS"
  source_ranges = ["0.0.0.0/0"]
  target_tags   = [local.name]
  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }
}

resource "google_compute_firewall" "admin_via_iap" {
  name          = "${local.name}-admin-iap"
  network       = google_compute_network.vpc.id
  direction     = "INGRESS"
  source_ranges = [local.iap_cidr]
  target_tags   = [local.name]
  allow {
    protocol = "tcp"
    ports    = ["22", "6443"]
  }
}

resource "google_compute_address" "ingress" {
  name   = "${local.name}-ingress"
  region = var.region
}

resource "google_service_account" "node" {
  account_id   = "${local.name}-node"
  display_name = "RankForge ${var.env} node (no project roles)"
}

resource "google_compute_instance" "server" {
  name                      = "${local.name}-server"
  zone                      = var.zone
  machine_type              = var.machine_type
  tags                      = [local.name]
  labels                    = local.labels
  allow_stopping_for_update = true

  boot_disk {
    initialize_params {
      image  = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size   = var.disk_gb
      type   = "pd-balanced"
      labels = local.labels
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.nodes.id
    access_config {
      nat_ip = google_compute_address.ingress.address
    }
  }

  scheduling {
    provisioning_model          = var.spot ? "SPOT" : "STANDARD"
    preemptible                 = var.spot
    automatic_restart           = !var.spot
    on_host_maintenance         = var.spot ? "TERMINATE" : "MIGRATE"
    instance_termination_action = var.spot ? "STOP" : null
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  service_account {
    email  = google_service_account.node.email
    scopes = ["https://www.googleapis.com/auth/logging.write", "https://www.googleapis.com/auth/monitoring.write"]
  }

  metadata = {
    enable-oslogin          = "TRUE"
    enable-guest-attributes = "TRUE"
    startup-script = templatefile("${path.module}/startup.sh.tftpl", {
      k3s_version = var.k3s_version
      public_ip   = google_compute_address.ingress.address
    })
  }
}
