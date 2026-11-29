# docker-k8s — GKE Platform with Microservices

> Modular, production-grade cloud-native platform on GCP. Infrastructure is cleanly divided into **Global Shared Infrastructure** (Artifact Registry), **Core Platform Infrastructure** (GCP APIs, VPC Network, and private GKE Cluster), and **Application Delivery** (Kubernetes Namespaces and Helm deployments driven dynamically by environment YAML declarations).

---

## Table of Contents

- [Overview & Architecture](#overview--architecture)
- [Repository Structure](#repository-structure)
- [Prerequisites](#prerequisites)
- [Workflow & Quick Start](#workflow--quick-start)
  - [Step 1: Provision Global Infrastructure (`terraform/global`)](#step-1-provision-global-infrastructure-terraformglobal)
  - [Step 2: Build & Push Container Images to Artifact Registry](#step-2-build--push-container-images-to-artifact-registry)
  - [Step 3: Provision Core Infrastructure (`terraform/core`)](#step-3-provision-core-infrastructure-terraformcore)
  - [Step 4: Deploy Microservices (`terraform/environments/dev`)](#step-4-deploy-microservices-terraformenvironmentsdev)
  - [Step 5: Verify & Access Services](#step-5-verify--access-services)
- [Microservices Catalog](#microservices-catalog)
  - [`news-service`](#news-service)
  - [`weather-service`](#weather-service)
- [Environment Declarations (`environments/dev/services.yaml`)](#environment-declarations-environmentsdevservicesyaml)
- [Helm Charts (`helm/`)](#helm-charts-helm)
- [Terraform Architecture](#terraform-architecture)
  - [`terraform/global`](#terraformglobal)
  - [`terraform/core`](#terraformcore)
  - [`terraform/environments/dev`](#terraformenvironmentsdev)
  - [`terraform/modules/`](#terraformmodules)
- [Testing Endpoints Locally](#testing-endpoints-locally)
- [Troubleshooting](#troubleshooting)
- [Security Controls](#security-controls)
- [Future Tasks & Roadmap](#future-tasks--roadmap)

---

## Overview & Architecture

The architecture decouples the lifecycle of the **Artifact Registry**, **Kubernetes cluster infrastructure**, and **application deployments**:

```
                              ┌────────────────────────────────────────────────────────────┐
                              │                        GCP PROJECT                         │
                              │                                                            │
  ┌────────────────────┐      │   ┌────────────────────────────────────────────────────┐   │
  │  terraform/global  │─────▶│   │  Global Infrastructure:                            │   │
  └────────────────────┘      │   │  • Artifact Registry Docker Repository             │   │
                              │   │    (us-east1-docker.pkg.dev/.../microservices)     │   │
                              │   └────────────────────────────────────────────────────┘   │
                              │                              ▲                             │
                              │                              │ (docker push linux/amd64)   │
                              │   ┌──────────────────────────┴─────────────────────────┐   │
                              │   │  Microservice Container Images:                    │   │
                              │   │  • news-service:0.1.0                              │   │
                              │   │  • weather-service:0.1.0                           │   │
                              │   └────────────────────────────────────────────────────┘   │
                              │                              ▲                             │
  ┌────────────────────┐      │   ┌──────────────────────────┴─────────────────────────┐   │
  │  terraform/core    │─────▶│   │  Core Platform Infrastructure:                     │   │
  └────────────────────┘      │   │  • VPC Network, Subnets, Cloud Router & NAT        │   │
                              │   │  • GKE Private Cluster (v1.36.4-gke.2377000)       │   │
                              │   │  • GKE Node SA with roles/artifactregistry.reader  │   │
                              │   └────────────────────────────────────────────────────┘   │
                              │                              ▲                             │
                              │                              │ (connects to existing GKE)  │
  ┌─────────────────────────┐ │   ┌──────────────────────────┴─────────────────────────┐   │
  │ environments/dev/       │ │   │  Application Delivery:                             │   │
  │ services.yaml           │ │   │  • Reads services.yaml config                      │   │
  │           │             │ │   │  • gke_namespace module creates target namespace   │   │
  │           ▼             │ │   │    (e.g., "dev-abc")                               │   │
  │ terraform/environments/ │────▶│  • Helm releases deploy microservices pulling      │   │
  │ dev                     │ │   │    images from Artifact Registry:                  │   │
  │                         │ │   │      ├── news-service:0.1.0                        │   │
  │                         │ │   │      └── weather-service:0.1.0                     │   │
  └─────────────────────────┘ │   └────────────────────────────────────────────────────┘   │
                              └────────────────────────────────────────────────────────────┘
```

---

## Repository Structure

```
docker-k8s/
├── environments/
│   └── dev/
│       └── services.yaml             # Manifest declaring microservice names & versions (e.g. 0.1.0)
│
├── services/                         # Microservices source code & container definitions
│   ├── README.md                     # Cross-platform Docker build & Artifact Registry push guide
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
│   ├── news-service/                 # Deployment, Service, HPA, SA (Artifact Registry image references)
│   └── weather-service/              # Deployment, Service, HPA, SA (Artifact Registry image references)
│
└── terraform/
    ├── README.md                     # Terraform-specific deep dive and module docs
    ├── global/                       # Shared global resources
    │   ├── main.tf                   # Invokes artifact_registry module
    │   ├── variables.tf              # project_id, region, repository_id
    │   ├── outputs.tf                # repository_url, docker_auth_command
    │   └── terraform.tfvars.example
    │
    ├── core/                         # Core GKE & Network infrastructure
    │   ├── main.tf                   # Invokes project_services, vpc, and gke modules
    │   ├── variables.tf              # Cluster sizing, kubernetes_version, enable_binary_authorization
    │   ├── outputs.tf                # Cluster endpoint, CA cert, get_credentials command, master_version
    │   └── terraform.tfvars.example
    │
    ├── environments/
    │   └── dev/                      # Application delivery to existing cluster
    │       ├── main.tf               # Dynamic yamldecode(services.yaml), creates namespace & helm releases
    │       ├── variables.tf          # project_id, region, cluster_name, image_repository_prefix
    │       ├── outputs.tf            # Namespaces created, deployed services & port-forward commands
    │       └── terraform.tfvars.example
    │
    └── modules/                      # Modular building blocks
        ├── artifact_registry/        # Google Artifact Registry Docker repository
        ├── project_services/         # Idempotently enables GCP service APIs
        ├── vpc/                      # VPC network, secondary ranges, Cloud Router, Cloud NAT
        ├── gke/                      # Private GKE cluster, version pin, node pool, node SA IAM
        └── gke_namespace/            # Reusable Kubernetes namespace module (kubernetes_namespace_v1)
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

### Step 1: Provision Global Infrastructure (`terraform/global`)

Provisions shared global resources, specifically the GCP Artifact Registry Docker repository (`microservices`).

```bash
cd terraform/global

cp terraform.tfvars.example terraform.tfvars
# Set project_id and region (us-east1) in terraform.tfvars

terraform init
terraform plan
terraform apply
```

---

### Step 2: Build & Push Container Images to Artifact Registry

Configure Docker authentication and build images targeting **`linux/amd64`** so they run properly on GKE's x86_64 worker nodes (especially when building from Apple Silicon Macs):

```bash
# 1. Authenticate Docker with GCP Artifact Registry
gcloud auth configure-docker us-east1-docker.pkg.dev

# 2. Build & push microservice images
cd ../../services

docker build --platform linux/amd64 -t us-east1-docker.pkg.dev/YOUR_PROJECT_ID/microservices/news-service:0.1.0 ./news-service
docker push us-east1-docker.pkg.dev/YOUR_PROJECT_ID/microservices/news-service:0.1.0

docker build --platform linux/amd64 -t us-east1-docker.pkg.dev/YOUR_PROJECT_ID/microservices/weather-service:0.1.0 ./weather-service
docker push us-east1-docker.pkg.dev/YOUR_PROJECT_ID/microservices/weather-service:0.1.0
```
*(Refer to [`services/README.md`](services/README.md) for full details).*

---

### Step 3: Provision Core Infrastructure (`terraform/core`)

This step creates the VPC, Cloud Router, Cloud NAT, and the private GKE cluster with the node pool service account granted `roles/artifactregistry.reader`.

```bash
cd ../terraform/core

cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars: set project_id, cluster_name, kubernetes_version (default: 1.36.4-gke.2377000)

terraform init
terraform plan
terraform apply
```

After provisioning completes (~10–12 minutes), configure local `kubectl`:
```bash
gcloud container clusters get-credentials gke-dev-abc-cluster \
  --region us-east1 \
  --project YOUR_PROJECT_ID
```

---

### Step 4: Deploy Microservices (`terraform/environments/dev`)

Connects to the **existing** cluster, reads [`environments/dev/services.yaml`](environments/dev/services.yaml), creates the target namespace (`dev-abc`), and deploys Helm releases pointing to Artifact Registry images.

```bash
cd ../environments/dev

cp terraform.tfvars.example terraform.tfvars
# Set project_id, cluster_name, and image_repository_prefix

terraform init
terraform plan
terraform apply
```

---

### Step 5: Verify & Access Services

```bash
# Check created namespaces
kubectl get namespaces -l managed-by=terraform

# Check pods in dev-abc namespace
kubectl get pods -n dev-abc

# Port-forward services to test locally
kubectl port-forward svc/news-service 3000:80 -n dev-abc &
kubectl port-forward svc/weather-service 3001:80 -n dev-abc &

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

### `terraform/global`
* **Focus**: Shared Global Resources.
* **Components**:
  * Provisions Google Artifact Registry Docker repository (`microservices`) in `us-east1` via `modules/artifact_registry`.
  * Provides outputs for Docker authentication and repository URL.

### `terraform/core`
* **Focus**: Cluster and Networking Lifecycle.
* **Components**:
  * Enables required Google APIs via `modules/project_services` (can be toggled via `enable_apis = false`).
  * Creates VPC and subnets with secondary IP ranges for pods (`10.4.0.0/14`) and services (`10.0.32.0/20`).
  * Cloud Router & Cloud NAT for private nodes outbound connectivity.
  * Private GKE cluster in `us-east1` with configurable Kubernetes version (`kubernetes_version`, default `1.36.4-gke.2377000`) and configurable Binary Authorization (`enable_binary_authorization`, default `false`).
  * Dedicated GKE node service account granted `roles/artifactregistry.reader` alongside logging and monitoring roles.

### `terraform/environments/dev`
* **Focus**: Application Delivery onto existing cluster.
* **Components**:
  * Uses `data "google_container_cluster"` to discover cluster endpoints and credentials dynamically.
  * Configures `kubernetes` and `helm` providers without requiring hardcoded certificates.
  * Dynamically manages namespaces and Helm releases based on `environments/dev/services.yaml`.
  * Dynamically sets `image.repository` (`${var.image_repository_prefix}/${each.key}`) and `image.tag` (`each.value.version`).

### `terraform/modules/`
* **`artifact_registry`**: Google Artifact Registry Docker repository management.
* **`project_services`**: Idempotent API enablement with `disable_on_destroy = false`.
* **`vpc`**: Custom VPC network, subnets, Cloud Router, and Cloud NAT.
* **`gke`**: Private GKE cluster, version pin, node service account with minimal IAM roles, Shielded VMs, and Workload Identity.
* **`gke_namespace`**: Standardized Kubernetes namespace creation with organizational metadata (`kubernetes_namespace_v1`).

---

## Testing Endpoints Locally & Inter-Service Communication

After port-forwarding with `kubectl port-forward`:

```bash
# Test news-service
curl http://localhost:3000/
curl http://localhost:3000/api/news | jq

# Test Inter-Service Communication (news-service calls weather-service over internal DNS)
curl "http://localhost:3000/api/news/with-weather?city=Tokyo" | jq
curl "http://localhost:3000/api/news/with-weather?city=London" | jq
curl http://localhost:3000/api/news/internal/weather-health | jq

# Test weather-service
curl http://localhost:3001/
curl http://localhost:3001/api/weather | jq
curl http://localhost:3001/api/weather/Tokyo | jq
curl "http://localhost:3001/api/weather/Tokyo/with-news" | jq
curl http://localhost:3001/api/weather/internal/news-health | jq
```

---

## Load Generation & Traffic Simulation

To visualize real user behavior, observe HPA autoscaling, and trace distributed logs in Google Cloud Logging / GKE Console:

### Option A: In-Cluster Continuous Load Generator Pod (Recommended)

When you deploy via `terraform/environments/dev`, an in-cluster `load-generator` pod is automatically provisioned (`enable_load_generator = true`). It continuously generates realistic traffic across news and weather services, heavily exercising the internal cross-service endpoints.

```bash
# Stream live logs of the load generator hitting services
kubectl logs -f deployment/load-generator -n dev-abc

# Inspect server-side access logs showing client requests and inter-service calls
kubectl logs -f deployment/news-service -n dev-abc
kubectl logs -f deployment/weather-service -n dev-abc
```

*(You can also deploy it manually via `kubectl apply -f k8s/load-generator.yaml -n dev-abc`).*

### Option B: Local Load Generation Script

Run the standalone CLI load generation script from your machine:

```bash
# Run against port-forwarded endpoints (or ingress)
./scripts/generate-load.sh --news-url http://localhost:3000 --weather-url http://localhost:3001 --rate 0.3

# Run a bounded test of 100 requests
./scripts/generate-load.sh --count 100 --rate 0.2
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

### 2. ImagePullBackOff: "no match for platform in manifest: not found"
If you build Docker images on Apple Silicon (M-series Macs), Docker defaults to `linux/arm64`. Standard GKE nodes run on `linux/amd64` (x86_64). You must build using `--platform linux/amd64`:
```bash
docker build --platform linux/amd64 -t us-east1-docker.pkg.dev/YOUR_PROJECT/microservices/news-service:0.1.0 ./news-service
docker push us-east1-docker.pkg.dev/YOUR_PROJECT/microservices/news-service:0.1.0
```

### 3. Binary Authorization Blocks Custom Images
If GKE logs report admission webhook denial by Binary Authorization, ensure `enable_binary_authorization = false` in `terraform/core/terraform.tfvars` (default) until signing attestors are configured.

---

## Security Controls

* **Private GKE Cluster**: Worker nodes do not have public IP addresses.
* **Egress Cloud NAT**: Worker nodes route outbound internet access through managed Cloud NAT.
* **Least-Privilege Node SA**: Nodes run under a dedicated service account with `roles/artifactregistry.reader` and no default compute editor permissions.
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

### 2. ✅ [COMPLETED] GCP Artifact Registry Integration & Remote Helm Deployments
* **Objective**: Replace local Docker images with container images hosted in Google Cloud Artifact Registry.
* **Implemented Solution**:
  * Created dedicated `terraform/modules/artifact_registry` module and `terraform/global/` configuration to manage the `microservices` Docker repository.
  * Updated GKE node service account in `terraform/modules/gke` with `roles/artifactregistry.reader`.
  * Updated `helm/news-service` and `helm/weather-service` values and `terraform/environments/dev/main.tf` to pull `0.1.0` remote images.
  * Added cross-platform (`--platform linux/amd64`) build and push documentation in [`services/README.md`](services/README.md).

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

### 4. ✅ [COMPLETED] Inter-Service Communication & In-Cluster Load Generation
* **Objective**: Enable direct, secure communication between microservices inside the cluster and simulate real traffic.
* **Implemented Solution**:
  * Implemented cross-service HTTP integration using in-cluster Kubernetes DNS (`http://weather-service.<namespace>.svc.cluster.local:80` and `http://news-service.<namespace>.svc.cluster.local:80`).
  * Added enriched endpoints (`/api/news/with-weather`, `/api/weather/:city/with-news`) and diagnostic connectivity checks (`/api/news/internal/weather-health`, `/api/weather/internal/news-health`).
  * Updated Helm charts with configurable target service URLs and wired dynamic FQDN resolution in `terraform/environments/dev/main.tf`.
  * Created in-cluster `load-generator` Deployment & ConfigMap managed via Terraform (`load_generator.tf`) and Kubernetes manifest (`k8s/load-generator.yaml`).
  * Developed local CLI load generation script (`scripts/generate-load.sh`) with colored output and statistical summaries.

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

### 7. Istio Service Mesh Integration (mTLS, Zero-Trust, Canary & Observability)
* **Objective**: Implement Istio Service Mesh to secure inter-service communication with transparent mutual TLS, enforce fine-grained zero-trust authorization, enable advanced traffic shifting, and gain deep visual observability.
* **Key Improvements**:
  * **Automatic mTLS & Zero-Trust Security**: Enforce `PeerAuthentication` (STRICT mode) across namespaces so all `news-service` ⟷ `weather-service` traffic is encrypted on the wire with automatically rotated X.509 certificates.
  * **Service-to-Service Access Control**: Implement `AuthorizationPolicy` CRDs to restrict `weather-service` so only authenticated requests from the `news-service` service account are permitted.
  * **Canary Traffic Shifting & Resilience**: Leverage `VirtualService` and `DestinationRule` to execute canary rollouts (e.g., 90% v0.1.0, 10% v0.2.0), automated retries, circuit breakers, and fault injection without altering Node.js application code.
  * **Deep Observability & Service Graph**: Connect Kiali, Prometheus, and Jaeger/Cloud Trace to visualize live inter-service traffic graphs, measure p50/p90/p99 latencies, and trace distributed request lifecycles.
  * **Istio Ingress Gateway**: Replace standard ingress controllers with an Istio Ingress Gateway supporting unified TLS termination, path routing, and rate-limiting.

---

## License

MIT
