##############################################################################
# Module: VPC – Variables
##############################################################################

variable "project_id" {
  description = "The GCP project ID where resources will be created"
  type        = string
}

variable "region" {
  description = "The GCP region for the VPC subnet"
  type        = string
}

variable "network_name" {
  description = "Name of the VPC network"
  type        = string
}

variable "subnet_name" {
  description = "Name of the GKE subnetwork"
  type        = string
}

variable "subnet_cidr" {
  description = "Primary CIDR range for the GKE subnet"
  type        = string
  default     = "10.0.0.0/20"
}

variable "pods_range_name" {
  description = "Name of the secondary IP range for Pods"
  type        = string
  default     = "pods"
}

variable "pods_cidr" {
  description = "Secondary CIDR range for Pods"
  type        = string
  default     = "10.4.0.0/14"
}

variable "services_range_name" {
  description = "Name of the secondary IP range for Services"
  type        = string
  default     = "services"
}

variable "services_cidr" {
  description = "Secondary CIDR range for Services"
  type        = string
  default     = "10.0.32.0/20"
}
