##############################################################################
# Root: dev environment – Outputs
##############################################################################

output "enabled_apis" {
  description = "List of GCP APIs enabled on the project (empty if enable_apis = false)"
  value       = var.enable_apis ? module.project_services[0].enabled_apis : []
}

output "cluster_name" {
  description = "GKE cluster name"
  value       = module.gke.cluster_name
}

output "cluster_location" {
  description = "GKE cluster region"
  value       = module.gke.cluster_location
}

output "node_zones" {
  description = "Zones where GKE nodes are running"
  value       = module.gke.node_zones
}

output "cluster_endpoint" {
  description = "GKE cluster API endpoint (sensitive)"
  value       = module.gke.cluster_endpoint
  sensitive   = true
}

output "node_pool_name" {
  description = "Name of the managed node pool"
  value       = module.gke.node_pool_name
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
  description = "Run this command to configure kubectl"
  value       = module.gke.get_credentials_command
}
