##############################################################################
# In-Cluster Load Generator
# Deploys a lightweight pod that continuously simulates user traffic,
# exercising cross-service communication between news-service and weather-service.
# Logs each request so you can trace metrics and logs in Google Cloud Logging.
##############################################################################

resource "kubernetes_config_map_v1" "load_generator_script" {
  count = var.enable_load_generator ? 1 : 0

  metadata {
    name      = "load-generator-script"
    namespace = module.gke_namespace.name
    labels = {
      "app.kubernetes.io/name"       = "load-generator"
      "app.kubernetes.io/part-of"   = "docker-k8s"
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }

  data = {
    "run-load.sh" = <<-EOT
      #!/bin/sh
      set -u

      NEWS_SVC="$${NEWS_SERVICE_URL:-http://news-service:80}"
      WEATHER_SVC="$${WEATHER_SERVICE_URL:-http://weather-service:80}"
      INTERVAL="$${REQUEST_INTERVAL:-0.5}"

      echo "============================================================"
      echo "  Starting GKE In-Cluster Load Generator"
      echo "  News Service    : $NEWS_SVC"
      echo "  Weather Service : $WEATHER_SVC"
      echo "  Request Interval: $${INTERVAL}s"
      echo "============================================================"

      COUNT=0
      while true; do
        COUNT=$((COUNT + 1))
        ROLL=$((COUNT % 100))

        case $((COUNT % 7)) in
          0) CITY="New%20York" ;;
          1) CITY="London" ;;
          2) CITY="Tokyo" ;;
          3) CITY="Sydney" ;;
          4) CITY="Mumbai" ;;
          5) CITY="Paris" ;;
          *) CITY="Berlin" ;;
        esac

        case $((COUNT % 4)) in
          0) CAT="Technology" ;;
          1) CAT="DevOps" ;;
          2) CAT="AI" ;;
          *) CAT="Cloud" ;;
        esac

        ARTICLE_ID=$(( (COUNT % 4) + 1 ))

        if [ "$ROLL" -lt 40 ]; then
          # Inter-service call: news-service -> weather-service
          URL="$NEWS_SVC/api/news/with-weather?city=$CITY"
          LABEL="[INTER-SVC] news -> weather ($CITY)"
        elif [ "$ROLL" -lt 60 ]; then
          # Inter-service call: weather-service -> news-service
          URL="$WEATHER_SVC/api/weather/$CITY/with-news"
          LABEL="[INTER-SVC] weather -> news ($CITY)"
        elif [ "$ROLL" -lt 75 ]; then
          URL="$NEWS_SVC/api/news?category=$CAT"
          LABEL="[NEWS] /api/news?category=$CAT"
        elif [ "$ROLL" -lt 85 ]; then
          URL="$NEWS_SVC/api/news/$ARTICLE_ID"
          LABEL="[NEWS] /api/news/$ARTICLE_ID"
        elif [ "$ROLL" -lt 95 ]; then
          URL="$WEATHER_SVC/api/weather/alerts/current"
          LABEL="[WEATHER] /api/weather/alerts/current"
        else
          URL="$NEWS_SVC/api/news/internal/weather-health"
          LABEL="[HEALTH] news -> weather ping"
        fi

        START_TS=$(date +%s%3N 2>/dev/null || date +%s)
        STATUS=$(curl -s -o /dev/null -w "%%{http_code}" --max-time 5 "$URL" 2>/dev/null || echo "000")
        END_TS=$(date +%s%3N 2>/dev/null || date +%s)
        DIFF=$((END_TS - START_TS))

        echo "[$(date +'%Y-%m-%dT%H:%M:%SZ')] #$COUNT $LABEL HTTP $STATUS ($${DIFF}ms)"
        sleep "$INTERVAL"
      done
    EOT
  }

  depends_on = [module.gke_namespace]
}

resource "kubernetes_deployment_v1" "load_generator" {
  count = var.enable_load_generator ? 1 : 0

  metadata {
    name      = "load-generator"
    namespace = module.gke_namespace.name
    labels = {
      "app.kubernetes.io/name"       = "load-generator"
      "app.kubernetes.io/part-of"   = "docker-k8s"
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        "app.kubernetes.io/name" = "load-generator"
      }
    }

    template {
      metadata {
        labels = {
          "app.kubernetes.io/name" = "load-generator"
        }
      }

      spec {
        container {
          name    = "load-generator"
          image   = "curlimages/curl:8.5.0"
          command = ["/bin/sh", "/scripts/run-load.sh"]

          env {
            name  = "NEWS_SERVICE_URL"
            value = "http://news-service.${module.gke_namespace.name}.svc.cluster.local:80"
          }

          env {
            name  = "WEATHER_SERVICE_URL"
            value = "http://weather-service.${module.gke_namespace.name}.svc.cluster.local:80"
          }

          env {
            name  = "REQUEST_INTERVAL"
            value = var.load_generator_rate
          }

          resources {
            requests = {
              cpu    = "25m"
              memory = "32Mi"
            }
            limits = {
              cpu    = "100m"
              memory = "64Mi"
            }
          }

          security_context {
            allow_privilege_escalation = false
            read_only_root_filesystem  = true
            run_as_non_root            = true
            run_as_user                = 100

            capabilities {
              drop = ["ALL"]
            }
          }

          volume_mount {
            name       = "script-volume"
            mount_path = "/scripts"
          }

          volume_mount {
            name       = "tmp-volume"
            mount_path = "/tmp"
          }
        }

        volume {
          name = "script-volume"
          config_map {
            name         = kubernetes_config_map_v1.load_generator_script[0].metadata[0].name
            default_mode = "0755"
          }
        }

        volume {
          name = "tmp-volume"
          empty_dir {}
        }
      }
    }
  }

  depends_on = [
    helm_release.services,
    kubernetes_config_map_v1.load_generator_script
  ]
}
