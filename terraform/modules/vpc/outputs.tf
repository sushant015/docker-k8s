##############################################################################
# Module: VPC – Outputs
##############################################################################

output "network_name" {
  description = "The name of the VPC network"
  value       = google_compute_network.vpc.name
}

output "network_self_link" {
  description = "The self-link of the VPC network"
  value       = google_compute_network.vpc.self_link
}

output "subnet_name" {
  description = "The name of the GKE subnet"
  value       = google_compute_subnetwork.gke_subnet.name
}

output "subnet_self_link" {
  description = "The self-link of the GKE subnet"
  value       = google_compute_subnetwork.gke_subnet.self_link
}

output "pods_range_name" {
  description = "The name of the secondary IP range for Pods"
  value       = var.pods_range_name
}

output "services_range_name" {
  description = "The name of the secondary IP range for Services"
  value       = var.services_range_name
}
