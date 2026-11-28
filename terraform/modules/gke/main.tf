##############################################################################
# Module: GKE
# Description: Creates a private GKE cluster with a managed node pool.
#
# Zone behaviour:
#   var.node_zones = []              → regional cluster, GKE picks all zones
#   var.node_zones = ["us-east1-b"] → single-zone node pool (dev/cost saving)
#   var.node_zones = ["us-east1-b", "us-east1-c"] → two specific zones
##############################################################################

locals {
  master_ipv4_cidr = "172.16.0.0/28"

  # When node_zones is empty, omit the field so GKE uses all regional zones.
  # When provided, pass them through to both the cluster and the node pool.
  effective_node_zones = length(var.node_zones) > 0 ? var.node_zones : null
}

##############################################################################
# Input validation (cross-variable guard – requires Terraform >= 1.5)
##############################################################################

check "node_pool_count_range" {
  assert {
    condition     = var.max_node_count >= var.min_node_count
    error_message = "max_node_count (${var.max_node_count}) must be >= min_node_count (${var.min_node_count})."
  }
}

##############################################################################
# Service Account for GKE nodes
##############################################################################

resource "google_service_account" "gke_node_sa" {
  project      = var.project_id
  account_id   = "${var.cluster_name}-node-sa"
  display_name = "GKE Node Service Account for ${var.cluster_name}"
}

resource "google_project_iam_member" "gke_node_sa_roles" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/monitoring.viewer",
    "roles/stackdriver.resourceMetadata.writer",
    "roles/artifactregistry.reader",
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.gke_node_sa.email}"
}

##############################################################################
# GKE Cluster
##############################################################################

resource "google_container_cluster" "primary" {
  project  = var.project_id
  name     = var.cluster_name
  location = var.region # always regional (control plane spans all zones)

  min_master_version = var.kubernetes_version

  # Restrict node zones when node_zones is provided.
  # null → omit the field → GKE picks all zones in the region.
  node_locations = local.effective_node_zones

  # Remove the default node pool after creation; we manage our own.
  remove_default_node_pool = true
  initial_node_count       = 1

  network    = var.network_name
  subnetwork = var.subnet_name

  # ── Networking ──────────────────────────────────────────────────────────
  networking_mode = "VPC_NATIVE"

  ip_allocation_policy {
    cluster_secondary_range_name  = var.pods_range_name
    services_secondary_range_name = var.services_range_name
  }

  # ── Private cluster config ───────────────────────────────────────────────
  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = false # keep public endpoint for kubectl access
    master_ipv4_cidr_block  = local.master_ipv4_cidr
  }

  # ── Master auth (disable legacy basic auth & certs) ──────────────────────
  master_auth {
    client_certificate_config {
      issue_client_certificate = false
    }
  }

  # ── Authorised networks for the control plane ────────────────────────────
  master_authorized_networks_config {
    dynamic "cidr_blocks" {
      for_each = var.master_authorized_networks
      content {
        cidr_block   = cidr_blocks.value.cidr_block
        display_name = cidr_blocks.value.display_name
      }
    }
  }

  # ── Addons ───────────────────────────────────────────────────────────────
  addons_config {
    http_load_balancing {
      disabled = false
    }
    horizontal_pod_autoscaling {
      disabled = false
    }
    network_policy_config {
      disabled = false
    }
    gcs_fuse_csi_driver_config {
      enabled = true
    }
  }

  # ── Network policy ───────────────────────────────────────────────────────
  network_policy {
    enabled  = true
    provider = "CALICO"
  }

  # ── Workload Identity ────────────────────────────────────────────────────
  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  # ── Binary Authorization ─────────────────────────────────────────────────
  binary_authorization {
    evaluation_mode = var.enable_binary_authorization ? "PROJECT_SINGLETON_POLICY_ENFORCE" : "DISABLED"
  }

  # ── Logging & Monitoring ─────────────────────────────────────────────────
  logging_config {
    enable_components = ["SYSTEM_COMPONENTS", "WORKLOADS"]
  }

  monitoring_config {
    enable_components = ["SYSTEM_COMPONENTS"]
    managed_prometheus {
      enabled = true
    }
  }

  # ── Security & maintenance ───────────────────────────────────────────────
  enable_shielded_nodes = true

  release_channel {
    channel = var.release_channel
  }

  maintenance_policy {
    recurring_window {
      start_time = "2024-01-01T02:00:00Z"
      end_time   = "2024-01-01T06:00:00Z"
      recurrence = "FREQ=WEEKLY;BYDAY=SA,SU"
    }
  }

  # ── Resource labels ──────────────────────────────────────────────────────
  resource_labels = var.labels

  lifecycle {
    ignore_changes = [
      # Ignore initial_node_count after creation
      initial_node_count,
    ]
  }

  # Disable Terraform deletion protection
  deletion_protection = false

  depends_on = [google_project_iam_member.gke_node_sa_roles]
}

##############################################################################
# Node Pool
##############################################################################

resource "google_container_node_pool" "primary_nodes" {
  project  = var.project_id
  name     = "${var.cluster_name}-node-pool"
  location = var.region # regional — matches the cluster location
  cluster  = google_container_cluster.primary.name

  version = var.kubernetes_version

  # Pin node pool to specific zones when provided; null = all regional zones.
  node_locations = local.effective_node_zones

  # ── Autoscaling ──────────────────────────────────────────────────────────
  autoscaling {
    min_node_count = var.min_node_count
    max_node_count = var.max_node_count
  }

  initial_node_count = var.min_node_count

  # ── Upgrade strategy ─────────────────────────────────────────────────────
  upgrade_settings {
    max_surge       = 1
    max_unavailable = 0
    strategy        = "SURGE"
  }

  # ── Node management ──────────────────────────────────────────────────────
  management {
    auto_repair  = true
    auto_upgrade = true
  }

  # ── Node configuration ───────────────────────────────────────────────────
  node_config {
    machine_type = var.machine_type
    disk_size_gb = var.disk_size_gb
    disk_type    = "pd-ssd"
    image_type   = "COS_CONTAINERD"

    service_account = google_service_account.gke_node_sa.email

    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform",
    ]

    # Workload Identity on nodes
    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    # Shielded instance config
    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }

    metadata = {
      disable-legacy-endpoints = "true"
    }

    labels = var.labels

    tags = ["gke-node", var.cluster_name]
  }
}
