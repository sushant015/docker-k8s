##############################################################################
# terraform/global – Outputs
##############################################################################

output "repository_id" {
  description = "The ID of the Artifact Registry repository"
  value       = module.artifact_registry.repository_id
}

output "repository_url" {
  description = "The base URL for Docker tag and push commands"
  value       = module.artifact_registry.repository_url
}

output "docker_auth_command" {
  description = "Command to authenticate Docker with this Artifact Registry"
  value       = "gcloud auth configure-docker ${var.location}-docker.pkg.dev"
}

output "sample_tag_and_push_commands" {
  description = "Sample commands to tag and push microservices"
  value = {
    news_service    = "docker tag news-service:0.1.0 ${module.artifact_registry.repository_url}/news-service:0.1.0 && docker push ${module.artifact_registry.repository_url}/news-service:0.1.0"
    weather_service = "docker tag weather-service:0.1.0 ${module.artifact_registry.repository_url}/weather-service:0.1.0 && docker push ${module.artifact_registry.repository_url}/weather-service:0.1.0"
  }
}
