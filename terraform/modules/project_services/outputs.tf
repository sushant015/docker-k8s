##############################################################################
# Module: project_services – Outputs
##############################################################################

output "enabled_apis" {
  description = "The set of API service names that were enabled"
  value       = keys(google_project_service.apis)
}

output "services_ready" {
  description = <<-EOT
    A dependency handle other modules can use in `depends_on`.
    Pass this output to depend on all APIs being active before
    creating any resources.
  EOT
  value       = google_project_service.apis
}
