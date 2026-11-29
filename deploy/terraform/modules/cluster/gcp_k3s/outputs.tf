output "ingress_ip" { value = google_compute_address.ingress.address }

output "instance_name" { value = google_compute_instance.server.name }

output "zone" { value = google_compute_instance.server.zone }
