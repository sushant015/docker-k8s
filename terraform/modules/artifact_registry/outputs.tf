##############################################################################
# Module: artifact_registry – Outputs
##############################################################################

output "repository_id" {
  description = "The ID of the created Artifact Registry repository"
  value       = google_artifact_registry_repository.repo.repository_id
}

output "name" {
  description = "The resource name of the repository"
  value       = google_artifact_registry_repository.repo.name
}

output "location" {
  description = "The location of the repository"
  value       = google_artifact_registry_repository.repo.location
}

output "repository_url" {
  description = "The base URL for Docker pushes and pulls"
  value       = "${google_artifact_registry_repository.repo.location}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.repo.repository_id}"
}
