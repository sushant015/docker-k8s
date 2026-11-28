##############################################################################
# terraform/core – Outputs
# These values are consumed by terraform/environments/<env> via
# a google_container_cluster data source (no remote state required).
##############################################################################

output "cluster_name" {
  description = "GKE cluster name (use as var.cluster_name in environments)"
  value       = module.gke.cluster_name
}

output "cluster_location" {
  description = "GKE cluster region"
  value       = module.gke.cluster_location
}

output "master_version" {
  description = "Current GKE master Kubernetes version"
  value       = module.gke.master_version
}

output "cluster_endpoint" {
  description = "GKE control-plane endpoint (sensitive)"
  value       = module.gke.cluster_endpoint
  sensitive   = true
}

output "cluster_ca_certificate" {
  description = "GKE cluster CA certificate (sensitive)"
  value       = module.gke.cluster_ca_certificate
  sensitive   = true
}

output "node_zones" {
  description = "Zones where GKE nodes are running"
  value       = module.gke.node_zones
}

output "node_service_account_email" {
  description = "Service account email used by GKE nodes"
  value       = module.gke.node_service_account_email
}

output "network_name" {
  description = "VPC network name"
  value       = module.vpc.network_name
}

output "subnet_name" {
  description = "GKE subnet name"
  value       = module.vpc.subnet_name
}

output "get_credentials_command" {
  description = "Run this command to configure kubectl after core apply"
  value       = module.gke.get_credentials_command
}

output "enabled_apis" {
  description = "GCP APIs enabled on the project (empty if enable_apis=false)"
  value       = var.enable_apis ? module.project_services[0].enabled_apis : []
}
