##############################################################################
# Root: dev environment – Variables
##############################################################################

variable "project_id" {
  description = "Existing GCP project ID hosting the GKE cluster"
  type        = string
}

variable "region" {
  description = "GCP region of the existing GKE cluster"
  type        = string
  default     = "us-east1"
}

variable "cluster_name" {
  description = "Name of the existing GKE cluster (created by terraform/core)"
  type        = string
  default     = "gke-dev-cluster"
}

variable "namespace" {
  description = "Kubernetes namespace under which all microservices will be deployed"
  type        = string
  default     = "news"
}

variable "services_config_file" {
  description = "Path to the services.yaml file (optional, defaults to environments/dev/services.yaml)"
  type        = string
  default     = ""
}

variable "image_repository_prefix" {
  description = "Optional container registry prefix (e.g. us-east1-docker.pkg.dev/PROJECT_ID/repo). Empty uses chart default."
  type        = string
  default     = ""
}

variable "image_tag_override" {
  description = "Optional override for container image tag across dev microservices (empty uses Helm chart default)"
  type        = string
  default     = ""
}

variable "replica_count_override" {
  description = "Optional override for replica count across dev microservices (0 uses Helm chart default)"
  type        = number
  default     = 0
}
