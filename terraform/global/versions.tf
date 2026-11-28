##############################################################################
# terraform/global – Provider & Backend configuration
##############################################################################

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0, < 7.0"
    }
  }

  # ── Remote state backend (configure when ready) ───────────────────────────
  # backend "gcs" {
  #   bucket = "your-tf-state-bucket"
  #   prefix = "global"
  # }
}

provider "google" {
  project = var.project_id
  region  = var.location
}
