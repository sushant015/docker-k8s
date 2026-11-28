##############################################################################
# terraform/core
# Purpose  : Provision the shared GKE cluster and its networking foundation.
#            All environments (dev, staging, prod) reference this cluster.
#
# Apply order:
#   1. terraform/core          → creates VPC + GKE cluster
#   2. terraform/environments/<env> → creates namespaces + deploys services
##############################################################################

##############################################################################
# 1. Enable required GCP APIs
#    Set enable_apis = false if your identity lacks serviceUsageAdmin,
#    then enable APIs manually with gcloud (see README).
##############################################################################

module "project_services" {
  source = "../modules/project_services"

  count = var.enable_apis ? 1 : 0

  project_id         = var.project_id
  services           = var.gcp_services
  disable_on_destroy = false
}

##############################################################################
# 2. VPC – network, subnet, Cloud Router, Cloud NAT
##############################################################################

module "vpc" {
  source = "../modules/vpc"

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
# 3. GKE – private cluster + managed node pool
##############################################################################

module "gke" {
  source = "../modules/gke"

  depends_on = [module.project_services]

  project_id   = var.project_id
  region       = var.region
  cluster_name = var.cluster_name
  node_zones   = var.node_zones

  # Networking
  network_name        = module.vpc.network_name
  subnet_name         = module.vpc.subnet_name
  pods_range_name     = module.vpc.pods_range_name
  services_range_name = module.vpc.services_range_name

  # Node pool
  min_node_count             = var.min_node_count
  max_node_count             = var.max_node_count
  machine_type               = var.machine_type
  disk_size_gb               = var.disk_size_gb
  release_channel            = var.release_channel
  kubernetes_version         = var.kubernetes_version
  enable_binary_authorization = var.enable_binary_authorization
  master_authorized_networks = var.master_authorized_networks

  labels = var.labels
}
