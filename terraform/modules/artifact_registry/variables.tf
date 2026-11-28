##############################################################################
# Module: artifact_registry – Variables
##############################################################################

variable "project_id" {
  description = "The GCP project ID where Artifact Registry will be created"
  type        = string
}

variable "location" {
  description = "The regional or multi-regional location of the repository (e.g. us-east1)"
  type        = string
  default     = "us-east1"
}

variable "repository_id" {
  description = "The unique identifier of the Artifact Registry repository"
  type        = string
  default     = "microservices"

  validation {
    condition     = can(regex("^[a-z]([a-z0-9-]*[a-z0-9])?$", var.repository_id))
    error_message = "repository_id must start with a letter and contain only lowercase letters, numbers, and hyphens."
  }
}

variable "description" {
  description = "Description of the repository"
  type        = string
  default     = "Docker repository for microservices"
}

variable "immutable_tags" {
  description = "Whether to prevent image tags from being overwritten"
  type        = bool
  default     = false
}

variable "labels" {
  description = "Labels to apply to the repository"
  type        = map(string)
  default = {
    managed-by = "terraform"
    scope      = "global"
  }
}
