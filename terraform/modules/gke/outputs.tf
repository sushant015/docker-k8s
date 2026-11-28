##############################################################################
# Module: GKE – Outputs
##############################################################################

output "cluster_name" {
  description = "The name of the GKE cluster"
  value       = google_container_cluster.primary.name
}

output "cluster_id" {
  description = "The unique identifier of the GKE cluster"
  value       = google_container_cluster.primary.id
}

output "cluster_endpoint" {
  description = "The IP address of the Kubernetes master endpoint"
  value       = google_container_cluster.primary.endpoint
  sensitive   = true
}

output "cluster_ca_certificate" {
  description = "Base64-encoded public certificate authority for the cluster"
  value       = google_container_cluster.primary.master_auth[0].cluster_ca_certificate
  sensitive   = true
}

output "cluster_location" {
  description = "The region of the GKE cluster (control plane location)"
  value       = google_container_cluster.primary.location
}

output "master_version" {
  description = "The current master Kubernetes version"
  value       = google_container_cluster.primary.master_version
}

output "node_zones" {
  description = <<-EOT
    The zones where node pool nodes are actually running.
    Matches var.node_zones when explicitly set; otherwise reflects all zones
    GKE chose within the region.
  EOT
  value       = google_container_node_pool.primary_nodes.node_locations
}

output "node_pool_name" {
  description = "The name of the node pool"
  value       = google_container_node_pool.primary_nodes.name
}

output "node_service_account_email" {
  description = "Email of the GKE node service account"
  value       = google_service_account.gke_node_sa.email
}

output "get_credentials_command" {
  description = "gcloud command to fetch kubeconfig for this cluster"
  value       = "gcloud container clusters get-credentials ${google_container_cluster.primary.name} --region ${var.region} --project ${var.project_id}"
}
