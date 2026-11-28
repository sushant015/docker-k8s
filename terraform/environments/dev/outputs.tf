##############################################################################
# Root: dev environment – Outputs
##############################################################################

output "cluster_name" {
  description = "GKE cluster targeted for deployment"
  value       = data.google_container_cluster.primary.name
}

output "namespace" {
  description = "Kubernetes namespace created and used for all microservices"
  value       = module.gke_namespace.name
}

output "deployed_services" {
  description = "Microservices deployed and their details"
  value = {
    for k, v in helm_release.services :
    k => {
      namespace = v.namespace
      chart     = v.chart
      version   = v.version
      status    = v.status
    }
  }
}

output "port_forward_commands" {
  description = "Commands to port-forward each deployed service locally"
  value = {
    for k, v in local.services :
    k => "kubectl port-forward svc/${k} ${k == "weather-service" ? "3001" : "3000"}:80 -n ${module.gke_namespace.name}"
  }
}
