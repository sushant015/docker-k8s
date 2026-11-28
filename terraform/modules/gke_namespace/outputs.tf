##############################################################################
# Module: gke_namespace – Outputs
##############################################################################

output "name" {
  description = "The name of the created Kubernetes namespace"
  value       = kubernetes_namespace_v1.this.metadata[0].name
}

output "id" {
  description = "The Terraform resource ID of the namespace"
  value       = kubernetes_namespace_v1.this.id
}

output "labels" {
  description = "The labels applied to the namespace"
  value       = kubernetes_namespace_v1.this.metadata[0].labels
}
