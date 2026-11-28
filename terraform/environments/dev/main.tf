##############################################################################
# Root: dev environment
# Description: Wires the project_services, VPC and GKE modules for dev
##############################################################################

##############################################################################
# 1. Enable required GCP APIs first
#    Set enable_apis = false in terraform.tfvars if your Terraform identity
#    lacks roles/serviceusage.serviceUsageAdmin, then enable APIs manually.
##############################################################################

module "project_services" {
  source = "../../modules/project_services"

  count = var.enable_apis ? 1 : 0

  project_id         = var.project_id
  services           = var.gcp_services
  disable_on_destroy = false
}

##############################################################################
# 2. VPC Module
##############################################################################

module "vpc" {
  source = "../../modules/vpc"

  depends_on = [module.project_services]

  project_id          = var.project_id
  region              = var.region
  network_name        = "${var.cluster_name}-vpc"
  subnet_name         = "${var.cluster_name}-subnet"
  subnet_cidr         = var.subnet_cidr
  pods_range_name     = "pods"
  pods_cidr           = var.pods_cidr
  services_range_name = "services"
  services_cidr       = var.services_cidr
}

##############################################################################
# 3. GKE Module
##############################################################################

module "gke" {
  source = "../../modules/gke"

  depends_on = [module.project_services]

  project_id   = var.project_id
  region       = var.region
  cluster_name = var.cluster_name

  # Zone configuration — dev: single zone to reduce cost
  node_zones = var.node_zones

  # Networking (outputs from VPC module)
  network_name        = module.vpc.network_name
  subnet_name         = module.vpc.subnet_name
  pods_range_name     = module.vpc.pods_range_name
  services_range_name = module.vpc.services_range_name

  # Node pool sizing
  min_node_count = var.min_node_count
  max_node_count = var.max_node_count
  machine_type   = var.machine_type
  disk_size_gb   = var.disk_size_gb

  # Cluster config
  release_channel            = var.release_channel
  master_authorized_networks = var.master_authorized_networks

  labels = var.labels
}
