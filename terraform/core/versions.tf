##############################################################################
# terraform/core – Provider & Backend configuration
##############################################################################

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0, < 7.0"
    }
  }

  # ── Remote state backend (configure before using in a team) ───────────────
  # backend "gcs" {
  #   bucket = "your-tf-state-bucket"
  #   prefix = "core"
  # }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
