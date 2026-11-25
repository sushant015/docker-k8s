##############################################################################
# Root: dev environment – Provider & Backend configuration
##############################################################################

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0, < 7.0"
    }
  }

  # ── Remote state (uncomment and configure for real environments) ──────────
  # backend "gcs" {
  #   bucket = "your-tf-state-bucket"
  #   prefix = "gke/dev"
  # }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
