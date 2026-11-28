##############################################################################
# Module: GKE – Variables
##############################################################################

variable "project_id" {
  description = "The GCP project ID where the GKE cluster will be created"
  type        = string
}

variable "region" {
  description = "The GCP region for the GKE cluster (e.g. us-east1)"
  type        = string
}

variable "node_zones" {
  description = <<-EOT
    Explicit list of zones within the region where nodes are provisioned.
    - Leave empty ([]) to let GKE spread nodes across ALL zones in the region
      (recommended for production — multi-zone high availability).
    - Set to a single zone (e.g. ["us-east1-b"]) for dev/test to minimise cost
      by running nodes in one zone only.
    Examples:
      []                                   → all zones (regional / HA)
      ["us-east1-b"]                       → single zone (dev)
      ["us-east1-b", "us-east1-c"]         → two specific zones
  EOT
  type        = list(string)
  default     = [] # default: GKE selects all zones in the region

  validation {
    condition = alltrue([
      for z in var.node_zones :
      can(regex("^[a-z]+-[a-z]+[0-9]-[a-z]$", z))
    ])
    error_message = "Each zone must match the GCP format: <region>-<letter>, e.g. us-east1-b."
  }
}

variable "cluster_name" {
  description = "Name of the GKE cluster"
  type        = string
}

variable "network_name" {
  description = "Name of the VPC network"
  type        = string
}

variable "subnet_name" {
  description = "Name of the subnet for GKE nodes"
  type        = string
}

variable "pods_range_name" {
  description = "Name of the secondary IP range used for Pods"
  type        = string
}

variable "services_range_name" {
  description = "Name of the secondary IP range used for Services"
  type        = string
}

variable "min_node_count" {
  description = "Minimum number of nodes per zone in the node pool"
  type        = number
  default     = 1

  validation {
    condition     = var.min_node_count >= 1
    error_message = "min_node_count must be at least 1."
  }
}

variable "max_node_count" {
  description = "Maximum number of nodes per zone in the node pool"
  type        = number
  default     = 3

  validation {
    condition     = var.max_node_count >= 1
    error_message = "max_node_count must be at least 1."
  }
}

variable "machine_type" {
  description = "Machine type for GKE nodes"
  type        = string
  default     = "e2-standard-4"
}

variable "disk_size_gb" {
  description = "Boot disk size in GB for GKE nodes"
  type        = number
  default     = 100

  validation {
    condition     = var.disk_size_gb >= 50
    error_message = "disk_size_gb must be at least 50 GB."
  }
}

variable "release_channel" {
  description = "GKE release channel (RAPID, REGULAR, STABLE)"
  type        = string
  default     = "REGULAR"

  validation {
    condition     = contains(["RAPID", "REGULAR", "STABLE"], var.release_channel)
    error_message = "release_channel must be one of: RAPID, REGULAR, STABLE."
  }
}

variable "kubernetes_version" {
  description = "Kubernetes version for the GKE cluster master and node pool"
  type        = string
  default     = "1.36.4-gke.2377000"
}

variable "enable_binary_authorization" {
  description = "Enable Binary Authorization policy enforcement (requires attestors/signatures; keep false for dev)"
  type        = bool
  default     = false
}

variable "master_authorized_networks" {
  description = "List of CIDR blocks allowed to access the Kubernetes master endpoint"
  type = list(object({
    cidr_block   = string
    display_name = string
  }))
  default = [
    {
      cidr_block   = "0.0.0.0/0"
      display_name = "all (restrict in production)"
    }
  ]
}

variable "labels" {
  description = "Labels to apply to all resources"
  type        = map(string)
  default     = {}
}

