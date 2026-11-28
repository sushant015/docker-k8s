##############################################################################
# Module: gke_namespace – Outputs
##############################################################################

output "name" {
  description = "The name of the created Kubernetes namespace"
  value       = kubernetes_namespace.this.metadata[0].name
}

output "id" {
  description = "The Terraform resource ID of the namespace"
  value       = kubernetes_namespace.this.id
}

output "labels" {
  description = "The labels applied to the namespace"
  value       = kubernetes_namespace.this.metadata[0].labels
}
