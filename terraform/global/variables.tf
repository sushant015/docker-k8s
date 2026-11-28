##############################################################################
# terraform/global – Variables
##############################################################################

variable "project_id" {
  description = "The GCP project ID"
  type        = string
}

variable "location" {
  description = "The regional location for Artifact Registry (e.g. us-east1)"
  type        = string
  default     = "us-east1"
}

variable "repository_id" {
  description = "The repository ID for the Docker Artifact Registry"
  type        = string
  default     = "microservices"
}

variable "description" {
  description = "Description for the Artifact Registry repository"
  type        = string
  default     = "Docker repository for microservices"
}
