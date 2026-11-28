##############################################################################
# Module: gke_namespace
# Description: Creates a Kubernetes namespace with standard labels and
#              annotations. Use one instance per logical domain/team.
##############################################################################

resource "kubernetes_namespace" "this" {
  metadata {
    name = var.name

    labels = merge(
      {
        "managed-by" = "terraform"
      },
      var.labels
    )

    annotations = var.annotations
  }
}
