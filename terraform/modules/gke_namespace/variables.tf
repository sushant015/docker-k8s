##############################################################################
# Module: gke_namespace – Variables
##############################################################################

variable "name" {
  description = "Name of the Kubernetes namespace (must be lowercase DNS-compatible)"
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{0,61}[a-z0-9]?$", var.name))
    error_message = "Namespace name must be lowercase alphanumeric and may contain hyphens."
  }
}

variable "labels" {
  description = "Additional labels to merge onto the namespace (managed-by=terraform is always added)"
  type        = map(string)
  default     = {}
}

variable "annotations" {
  description = "Annotations to add to the namespace metadata"
  type        = map(string)
  default     = {}
}
