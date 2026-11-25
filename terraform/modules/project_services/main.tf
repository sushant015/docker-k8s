##############################################################################
# Module: project_services
# Description: Enables a configurable list of GCP APIs on an existing project.
#              All downstream modules should depend on this module so resources
#              are never created before the required APIs are active.
##############################################################################

resource "google_project_service" "apis" {
  for_each = toset(var.services)

  project = var.project_id
  service = each.value

  # Keep the API enabled even if Terraform later removes it from the list,
  # to avoid accidental disruption of other workloads sharing the project.
  disable_on_destroy         = var.disable_on_destroy
  disable_dependent_services = false
}
