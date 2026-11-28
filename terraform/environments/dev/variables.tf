##############################################################################
# Root: dev environment – Variables
##############################################################################

# ── Required ──────────────────────────────────────────────────────────────

variable "project_id" {
  description = "Existing GCP project ID where all resources will be provisioned"
  type        = string
}

variable "enable_apis" {
  description = <<-EOT
    Whether to let Terraform enable GCP APIs via the project_services module.
    Requires the Terraform identity to have roles/serviceusage.serviceUsageAdmin
    on the project. Set to false if the APIs are already enabled or if your
    identity lacks that permission (enable them manually with gcloud instead).
  EOT
  type        = bool
  default     = true
}

# ── GCP APIs ──────────────────────────────────────────────────────────────

variable "gcp_services" {
  description = "List of GCP APIs to enable on the project before provisioning resources"
  type        = list(string)
  default = [
    "compute.googleapis.com",
    "container.googleapis.com",
    "iam.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "stackdriver.googleapis.com",
    "artifactregistry.googleapis.com",
    "servicenetworking.googleapis.com",
  ]
}

# ── Region ────────────────────────────────────────────────────────────────

variable "region" {
  description = "GCP region for the cluster (must be in us-east)"
  type        = string
  default     = "us-east1"

  validation {
    condition     = startswith(var.region, "us-east")
    error_message = "Region must be in the us-east* family (e.g. us-east1, us-east4, us-east5)."
  }
}

# ── Cluster ───────────────────────────────────────────────────────────────

variable "cluster_name" {
  description = "Name of the GKE cluster and resource prefix"
  type        = string
  default     = "gke-dev-cluster"
}

variable "node_zones" {
  description = <<-EOT
    Zones within the region where GKE nodes are provisioned.
    - []               → all zones in the region (HA / production)
    - ["us-east1-b"]   → single zone (dev — lower cost, 1 zone)
    - ["us-east1-b","us-east1-c"] → two zones
  EOT
  type        = list(string)
  default     = ["us-east1-b"] # dev default: single zone to minimise cost
}

variable "release_channel" {
  description = "GKE release channel (RAPID, REGULAR, STABLE)"
  type        = string
  default     = "REGULAR"
}

# ── Networking ────────────────────────────────────────────────────────────

variable "subnet_cidr" {
  description = "Primary CIDR for the GKE subnet"
  type        = string
  default     = "10.0.0.0/20"
}

variable "pods_cidr" {
  description = "Secondary CIDR for GKE pods"
  type        = string
  default     = "10.4.0.0/14"
}

variable "services_cidr" {
  description = "Secondary CIDR for GKE services"
  type        = string
  default     = "10.0.32.0/20"
}

variable "master_authorized_networks" {
  description = "CIDR blocks allowed to reach the Kubernetes API server"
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

# ── Node pool ─────────────────────────────────────────────────────────────

variable "min_node_count" {
  description = "Minimum nodes per zone in the node pool"
  type        = number
  default     = 1
}

variable "max_node_count" {
  description = "Maximum nodes per zone in the node pool"
  type        = number
  default     = 3
}

variable "machine_type" {
  description = "GCE machine type for GKE nodes"
  type        = string
  default     = "e2-standard-4"
}

variable "disk_size_gb" {
  description = "Boot disk size for each GKE node (GB)"
  type        = number
  default     = 100
}

# ── Meta ──────────────────────────────────────────────────────────────────

variable "labels" {
  description = "Labels to apply to all GCP resources"
  type        = map(string)
  default = {
    env        = "dev"
    managed-by = "terraform"
  }
}
