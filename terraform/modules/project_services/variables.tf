##############################################################################
# Module: project_services – Variables
##############################################################################

variable "project_id" {
  description = "The GCP project ID on which APIs will be enabled"
  type        = string
}

variable "services" {
  description = <<-EOT
    List of GCP service (API) names to enable, e.g.:
      ["compute.googleapis.com", "container.googleapis.com"]
    See: https://cloud.google.com/service-usage/docs/enabled-service
  EOT
  type        = list(string)

  validation {
    condition     = length(var.services) > 0
    error_message = "At least one service must be specified."
  }
}

variable "disable_on_destroy" {
  description = <<-EOT
    Whether to disable the API when the resource is destroyed.
    Set to false (default) in shared projects to avoid disrupting other workloads.
  EOT
  type        = bool
  default     = false
}
