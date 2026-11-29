##############################################################################
# Root: dev environment
# Description: Connects to existing GKE cluster (created by terraform/core),
#              creates the environment namespace via module.gke_namespace,
#              and deploys microservices specified in environments/dev/services.yaml
#              under that single namespace using each service's Helm chart.
##############################################################################

locals {
  services_file = var.services_config_file != "" ? var.services_config_file : "${path.module}/../../../environments/dev/services.yaml"
  config        = yamldecode(file(local.services_file))

  # Normalized map of microservices to deploy
  services = {
    for svc in local.config.microservices :
    svc.name => {
      name    = svc.name
      version = lookup(svc, "version", "0.1.0")
    }
  }
}

# ── Create the environment namespace using the gke_namespace module ─────────
module "gke_namespace" {
  source = "../../modules/gke_namespace"

  name = var.namespace

  labels = {
    environment = "dev"
    managed-by  = "terraform"
  }

  annotations = {
    "docker-k8s.io/environment" = "dev"
  }
}

# ── Deploy microservices via Helm under the common namespace ────────────────
# Standard practice: Container specifications (image, tag, ports, probes)
# are maintained inside each service's Helm chart (values.yaml).
resource "helm_release" "services" {
  for_each = local.services

  name      = each.key
  namespace = module.gke_namespace.name
  chart     = "${path.module}/../../../helm/${each.key}"
  version   = each.value.version

  set = concat(
    # Set image.tag directly from the version specified in services.yaml
    [{
      name  = "image.tag"
      value = each.value.version
    }],
    var.image_repository_prefix != "" ? [{
      name  = "image.repository"
      value = "${var.image_repository_prefix}/${each.key}"
    }] : [],
    var.image_tag_override != "" ? [{
      name  = "image.tag"
      value = var.image_tag_override
    }] : [],
    var.replica_count_override > 0 ? [{
      name  = "replicaCount"
      value = tostring(var.replica_count_override)
    }] : [],
    # Wire in-cluster internal DNS communication between services
    each.key == "news-service" ? [{
      name  = "weatherService.url"
      value = "http://weather-service.${module.gke_namespace.name}.svc.cluster.local"
    }] : [],
    each.key == "weather-service" ? [{
      name  = "newsService.url"
      value = "http://news-service.${module.gke_namespace.name}.svc.cluster.local"
    }] : []
  )

  wait          = false
  recreate_pods = false
  timeout       = 300

  depends_on = [module.gke_namespace]
}
