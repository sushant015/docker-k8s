##############################################################################
# terraform/global
# Purpose: Provision global shared GCP resources such as Artifact Registry
#          Docker repositories used across environments (dev, staging, prod).
##############################################################################

module "artifact_registry" {
  source = "../modules/artifact_registry"

  project_id    = var.project_id
  location      = var.location
  repository_id = var.repository_id
  description   = var.description

  labels = {
    managed-by = "terraform"
    scope      = "global"
  }
}
