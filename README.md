# docker-k8s — GKE Platform with Microservices

> Modular, production-grade cloud-native platform on GCP. Infrastructure is cleanly divided into **Core Platform Infrastructure** (GCP APIs, VPC Network, and GKE Cluster) and **Application Delivery** (Kubernetes Namespaces and Helm deployments driven dynamically by environment YAML declarations).

---

## Table of Contents

- [Overview & Architecture](#overview--architecture)
- [Repository Structure](#repository-structure)
- [Prerequisites](#prerequisites)
- [Workflow & Quick Start](#workflow--quick-start)
  - [Step 1: Build Container Images Locally](#step-1-build-container-images-locally)
  - [Step 2: Provision Core Infrastructure (`terraform/core`)](#step-2-provision-core-infrastructure-terraformcore)
  - [Step 3: Deploy Microservices (`terraform/environments/dev`)](#step-3-deploy-microservices-terraformenvironmentsdev)
  - [Step 4: Verify & Access Services](#step-4-verify--access-services)
- [Microservices Catalog](#microservices-catalog)
  - [`news-service`](#news-service)
  - [`weather-service`](#weather-service)
- [Environment Declarations (`environments/dev/services.yaml`)](#environment-declarations-environmentsdevservicesyaml)
- [Helm Charts (`helm/`)](#helm-charts-helm)
- [Terraform Architecture](#terraform-architecture)
  - [`terraform/core`](#terraformcore)
  - [`terraform/environments/dev`](#terraformenvironmentsdev)
  - [`terraform/modules/`](#terraformmodules)
- [Testing Endpoints Locally](#testing-endpoints-locally)
- [Troubleshooting](#troubleshooting)
- [Security Controls](#security-controls)
- [Future Tasks & Roadmap](#future-tasks--roadmap)

---

## Overview & Architecture

The architecture decouples the lifecycle of the **Kubernetes cluster infrastructure** from the **application deployments**:

```
                              ┌────────────────────────────────────────────────────────────┐
                              │                        GCP PROJECT                         │
                              │                                                            │
  ┌──────────────────┐        │   ┌────────────────────────────────────────────────────┐   │
  │  terraform/core  │───────▶│   │  Core Infrastructure:                              │   │
  └──────────────────┘        │   │  • project_services (APIs)                         │   │
                              │   │  • VPC Network, Subnets, Cloud Router & NAT        │   │
                              │   │  • GKE Private Cluster & Autoscaling Node Pool     │   │
                              │   └────────────────────────────────────────────────────┘   │
                              │                              ▲                             │
                              │                              │ (connects to existing GKE)  │
  ┌─────────────────────────┐ │   ┌──────────────────────────┴─────────────────────────┐   │
  │ environments/dev/       │ │   │  Application Delivery:                             │   │
  │ services.yaml           │ │   │  • Reads services.yaml config                      │   │
  │           │             │ │   │  • gke_namespace module creates target namespace   │   │
  │           ▼             │ │   │    (var.namespace, e.g. "news")                    │   │
  │ terraform/environments/ │────▶│  • Helm releases deploy microservices under        │   │
  │ dev                     │ │   │    that namespace:                                 │   │
  │                         │ │   │      ├── news-service:local                        │   │
  │                         │ │   │      └── weather-service:local                     │   │
  └─────────────────────────┘ │   └────────────────────────────────────────────────────┘   │
                              └────────────────────────────────────────────────────────────┘
```

---

## Repository Structure

```
docker-k8s/
├── environments/
│   └── dev/
│       └── services.yaml             # Manifest declaring microservices, versions, namespaces & ports
│
├── services/                         # Microservices source code & container definitions
│   ├── README.md                     # Local Docker build, test & push instructions
│   ├── news-service/
│   │   ├── Dockerfile                # Multi-stage build, non-root user (appuser), /healthz probe
│   │   ├── package.json
│   │   └── src/                      # Express API serving mock news articles
│   └── weather-service/
│       ├── Dockerfile                # Multi-stage build, non-root user (appuser), /healthz probe
│       ├── package.json
│       └── src/                      # Express API serving mock weather & forecast data
│
├── helm/                             # Reusable Helm charts
│   ├── news-service/                 # Deployment, Service, HPA, SA (defaults to local image)
│   └── weather-service/              # Deployment, Service, HPA, SA (defaults to local image)
│
└── terraform/
    ├── README.md                     # Terraform-specific deep dive
    ├── core/                         # Core GKE & Network infrastructure
    │   ├── main.tf                   # Invokes project_services, vpc, and gke modules
    │   ├── variables.tf              # Cluster sizing, region (us-east), node_zones, CIDRs
    │   ├── outputs.tf                # Cluster endpoint, CA cert, get_credentials command
    │   ├── versions.tf               # Google provider constraints
    │   └── terraform.tfvars.example
    │
    ├── environments/
    │   └── dev/                      # Application delivery to existing cluster
    │       ├── main.tf               # Dynamic yamldecode(services.yaml), creates namespaces & helm releases
    │       ├── variables.tf          # project_id, region, cluster_name, services_config_file
    │       ├── outputs.tf            # Namespaces created, deployed services & port-forward commands
    │       ├── versions.tf           # Connects data.google_container_cluster to k8s/helm providers
    │       └── terraform.tfvars.example
    │
    └── modules/                      # Modular building blocks
        ├── project_services/         # Idempotently enables GCP service APIs
        ├── vpc/                      # VPC network, secondary ranges, Cloud Router, Cloud NAT
        ├── gke/                      # Private GKE cluster, single-zone/multi-zone node pool, node SA
        └── gke_namespace/            # Reusable Kubernetes namespace module with standard labels
```

---

## Prerequisites

| Tool | Version | Purpose |
|---|---|---|
| [Terraform](https://developer.hashicorp.com/terraform/downloads) | ≥ 1.5.0 | Infrastructure as Code |
| [gcloud CLI](https://cloud.google.com/sdk/docs/install) | latest | Google Cloud authentication & cluster management |
| [Docker](https://docs.docker.com/get-docker/) | ≥ 24.0 | Container image building |
| [kubectl](https://kubernetes.io/docs/tasks/tools/) | ≥ 1.28 | Kubernetes cluster interaction |
| [Helm](https://helm.sh/docs/intro/install/) | ≥ 3.14 | Package manager for Kubernetes |

---

## Workflow & Quick Start

### Step 1: Build Container Images Locally

Before deploying, build the Docker images for the services on your local machine:

```bash
cd services

# Build both images
docker build -t news-service:local ./news-service
docker build -t weather-service:local ./weather-service
```
*(Refer to [`services/README.md`](services/README.md) for local container testing and registry pushing options).*

---

### Step 2: Provision Core Infrastructure (`terraform/core`)

This step creates the VPC, Cloud NAT, and the GKE private cluster.

```bash
cd terraform/core

# Copy sample configuration
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars: set your GCP project_id

# Initialize and apply
terraform init
terraform plan
terraform apply
```

After provisioning completes (~10–12 minutes), configure your local `kubectl`:
```bash
gcloud container clusters get-credentials gke-dev-cluster \
  --region us-east1 \
  --project YOUR_PROJECT_ID
```

---

### Step 3: Deploy Microservices (`terraform/environments/dev`)

This step connects to the **existing** cluster, reads [`environments/dev/services.yaml`](environments/dev/services.yaml), creates the target namespaces, and deploys the Helm releases.

```bash
cd terraform/environments/dev

# Copy sample configuration
cp terraform.tfvars.example terraform.tfvars
# Ensure project_id and cluster_name match your core infrastructure

# Initialize and apply
terraform init
terraform plan
terraform apply
```

---

### Step 4: Verify & Access Services

```bash
# Check created namespaces
kubectl get namespaces -l managed-by=terraform

# Check pods in the namespace
kubectl get pods -n news

# Port-forward services to test locally
kubectl port-forward svc/news-service 3000:80 -n news &
kubectl port-forward svc/weather-service 3001:80 -n news &

# Send test requests
curl http://localhost:3000/api/news
curl http://localhost:3001/api/weather
```

---

## Microservices Catalog

### `news-service`
* **Internal Port**: `3000`
* **Purpose**: Publishes tech news articles, categories, and tags.
* **Key Endpoints**:
  * `GET /healthz` — Health check probe
  * `GET /readyz` — Readiness probe
  * `GET /api/news` — Get all news (supports `?category=`, `?tag=`, `?limit=`)
  * `GET /api/news/:id` — Get news item by ID
  * `GET /api/news/categories/all` — Distinct categories list

### `weather-service`
* **Internal Port**: `3000` (mapped locally to `3001`)
* **Purpose**: Real-time city weather reports, 3-day forecasts, and active weather alerts.
* **Key Endpoints**:
  * `GET /healthz` — Health check probe
  * `GET /readyz` — Readiness probe
  * `GET /api/weather` — Get all weather reports (supports `?country=`, `?condition=`)
  * `GET /api/weather/:city` — Weather and 3-day forecast for a city (e.g. `New York`, `London`, `Tokyo`)
  * `GET /api/weather/alerts/current` — Active weather alerts

---

## Environment Declarations (`environments/dev/services.yaml`)

Application deployments are declared in [`environments/dev/services.yaml`](environments/dev/services.yaml) without needing any namespace keys:

```yaml
microservices:
  - name: news-service
    version: "0.1.0"

  - name: weather-service
    version: "0.1.0"
```

Terraform reads this file:
1. It provisions the environment namespace (defined by `var.namespace`, defaulting to `"news"`) via `module.gke_namespace`.
2. It provisions a `helm_release` for every microservice listed in `services.yaml`, deploying them under that single namespace.

---

## Helm Charts (`helm/`)

Each service has a standardized Helm chart in `helm/<service-name>`:
* **Deployment**: Configured with rolling updates (`maxSurge: 1`, `maxUnavailable: 0`), non-root security context (`appuser` UID 1000), read-only root filesystem, and `/tmp` emptyDir volume mounts.
* **Local Image Defaults**: Configured with `image.pullPolicy: IfNotPresent` and `image.tag: local` for rapid local iteration.
* **Autoscaling**: Built-in `HorizontalPodAutoscaler` (HPA v2) monitoring CPU (70%) and Memory (80%).
* **Probes**: Configured for HTTP `/healthz` (liveness) and `/readyz` (readiness).

---

## Terraform Architecture

### `terraform/core`
* **Focus**: Cluster and Networking Lifecycle.
* **Components**:
  * Enables required Google APIs via `modules/project_services`.
  * Creates VPC and subnets with secondary IP ranges for pods (`10.4.0.0/14`) and services (`10.0.32.0/20`).
  * Cloud Router & Cloud NAT for private nodes outbound connectivity.
  * Private GKE cluster in `us-east1` with node pool autoscaling (min 1, max 3) constrained to a single zone in dev (`us-east1-b`) to save costs.

### `terraform/environments/dev`
* **Focus**: Application Delivery onto existing cluster.
* **Components**:
  * Uses `data "google_container_cluster"` to discover cluster endpoints and credentials dynamically.
  * Configures `kubernetes` and `helm` providers without requiring hardcoded certificates.
  * Dynamically manages namespaces and Helm releases based on `environments/dev/services.yaml`.

### `terraform/modules/`
* **`project_services`**: Idempotent API enablement with `disable_on_destroy = false`.
* **`vpc`**: Custom VPC network, subnets, Cloud Router, and Cloud NAT.
* **`gke`**: Private GKE cluster, custom node service account with minimal IAM roles, Shielded VMs, and Workload Identity.
* **`gke_namespace`**: Standardized Kubernetes namespace creation with organizational metadata.

---

## Testing Endpoints Locally

After port-forwarding with `kubectl port-forward`:

```bash
# Test news-service
curl http://localhost:3000/
curl http://localhost:3000/api/news | jq
curl "http://localhost:3000/api/news?category=DevOps" | jq
curl http://localhost:3000/api/news/categories/all | jq

# Test weather-service
curl http://localhost:3001/
curl http://localhost:3001/api/weather | jq
curl http://localhost:3001/api/weather/Tokyo | jq
curl http://localhost:3001/api/weather/alerts/current | jq
```

---

## Troubleshooting

### 1. Missing Permissions to Enable APIs
If your account lacks `roles/serviceusage.serviceUsageAdmin`, set `enable_apis = false` in `terraform/core/terraform.tfvars` and enable them manually:
```bash
gcloud services enable \
  container.googleapis.com compute.googleapis.com \
  iam.googleapis.com cloudresourcemanager.googleapis.com \
  logging.googleapis.com monitoring.googleapis.com \
  artifactregistry.googleapis.com \
  --project=YOUR_PROJECT_ID
```

### 2. Node Pool Pod Scheduling / Image Pull on Remote GKE
If using remote GKE nodes that cannot reach your local Docker daemon, push the local images to Google Artifact Registry:
```bash
gcloud auth configure-docker us-east1-docker.pkg.dev
docker tag news-service:local us-east1-docker.pkg.dev/YOUR_PROJECT/news-service/news-service:0.1.0
docker push us-east1-docker.pkg.dev/YOUR_PROJECT/news-service/news-service:0.1.0
```
Update the `image.repository` field in [`environments/dev/services.yaml`](environments/dev/services.yaml) accordingly.

---

## Security Controls

* **Private GKE Cluster**: Worker nodes do not have public IP addresses.
* **Egress Cloud NAT**: Worker nodes route outbound internet access through managed Cloud NAT.
* **Least-Privilege Node SA**: Nodes run under a dedicated service account without default compute editor permissions.
* **Non-Root Containers**: Dockerfiles enforce `USER appuser` (UID 1000).
* **Hardened SecurityContext**: Containers enforce `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`, and drop all Linux capabilities (`drop: ["ALL"]`).
* **Shielded Nodes**: Secure Boot and integrity monitoring enabled across all GKE nodes.

---

## Future Tasks & Roadmap

The following tasks are planned for upcoming iterations to evolve this platform into an enterprise-ready GitOps pipeline:

### 1. BuildKit Integration for Docker Image Builds
* **Objective**: Leverage Docker BuildKit (`DOCKER_BUILDKIT=1` or `docker buildx`) for faster, optimized, and multi-architecture image compilation.
* **Key Improvements**:
  * Utilize cache mounts (`RUN --mount=type=cache,target=/root/.npm`) to avoid re-downloading npm packages across rebuilds.
  * Multi-platform builds (`--platform linux/amd64,linux/arm64`) to ensure seamless execution on Apple Silicon (M-series) workstations and x86 GCP node pools.
  * Secret mounting (`--mount=type=secret`) for secure private dependency ingestion during container build time.

### 2. GCP Artifact Registry Integration & Remote Helm Deployments
* **Objective**: Replace local Docker images with container images hosted in Google Cloud Artifact Registry.
* **Key Improvements**:
  * Add a dedicated Artifact Registry Terraform resource within `terraform/core`.
  * Create a CI/CD build script or GitHub Actions workflow to tag images with Git commit SHA and push to `us-east1-docker.pkg.dev/<PROJECT_ID>/microservices/`.
  * Update Helm charts to pull remote images with configurable registry, tag, and image pull secrets where required.

### 3. Umbrella Helm Chart
* **Objective**: Eliminate individual standalone Helm charts for each microservice and transition to a centralized **Umbrella Chart**.
* **Key Improvements**:
  * Create `helm/app-umbrella` with subchart dependencies defined in `Chart.yaml`:
    ```yaml
    dependencies:
      - name: news-service
        version: 0.1.0
        repository: "file://../news-service"
      - name: weather-service
        version: 0.1.0
        repository: "file://../weather-service"
    ```
  * Manage global configurations (shared domain, ingress, environment labels, secrets) and per-service overrides from a single, unified `values.yaml`.

### 4. Inter-Service Communication & Service Mesh Readiness
* **Objective**: Enable direct, secure communication between microservices inside the cluster.
* **Key Improvements**:
  * Consume services via Kubernetes in-cluster DNS service discovery:
    `http://<service-name>.<namespace>.svc.cluster.local:80`
    *(e.g., `news-service` calling `weather-service.news.svc.cluster.local` to enrich news articles with city weather).*
  * Implement mutual TLS (mTLS) or Kubernetes `NetworkPolicy` resources to enforce strict zero-trust pod-to-pod communication rules.
  * Add distributed tracing headers (OpenTelemetry/W3C TraceContext) across service hops.

### 5. Automated Project Creation with Billing Account in Terraform Core
* **Objective**: Support full bootstrap automation by creating new GCP projects on demand via Terraform instead of requiring a pre-existing project.
* **Key Improvements**:
  * Add `google_project` and `google_project_service` resources in `terraform/core`:
    ```hcl
    resource "google_project" "env_project" {
      name            = var.project_name
      project_id      = var.project_id
      billing_account = var.billing_account_id
      org_id          = var.org_id
    }
    ```
  * Enable automatic API activation and service account permission binding immediately following project creation.

### 6. Generic, Reusable Multi-Environment Terraform Architecture
* **Objective**: Remove code duplication between environments (`dev`, `staging`, `prod`) by refactoring `terraform/core` and `terraform/environments` into reusable root modules.
* **Key Improvements**:
  * Promote root configurations into parameter-driven modules or adopt a clean directory pattern with environment `.tfvars` files:
    ```bash
    # Single codebase applied with environment inputs
    terraform apply -var-file=config/dev.tfvars
    terraform apply -var-file=config/prod.tfvars
    ```
  * Integrate Terraform Workspaces or Terragrunt for DRY state management, allowing any environment to provision its own project, GKE cluster, namespace, and applications with zero code duplication.

---

## License

MIT
