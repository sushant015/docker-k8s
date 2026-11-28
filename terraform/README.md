# Terraform Infrastructure & Application Delivery

> Production-grade, modular Terraform architecture for Google Cloud. Infrastructure lifecycle is partitioned into **Core Foundation** (VPC, Cloud NAT, and GKE Private Cluster) and **Application Delivery** (Namespace provisioning and Helm microservice deployments).

---

## Table of Contents

- [Architectural Separation](#architectural-separation)
- [Directory Structure](#directory-structure)
- [Prerequisites & Authentication](#prerequisites--authentication)
- [Step-by-Step Execution Workflow](#step-by-step-execution-workflow)
  - [Step 1: Provision Cluster & Networking (`terraform/core`)](#step-1-provision-cluster--networking-terraformcore)
  - [Step 2: Deploy Applications & Namespaces (`terraform/environments/dev`)](#step-2-deploy-applications--namespaces-terraformenvironmentsdev)
- [Terraform Modules Reference](#terraform-modules-reference)
  - [`modules/project_services`](#modulesproject_services)
  - [`modules/vpc`](#modulesvpc)
  - [`modules/gke`](#modulesgke)
  - [`modules/gke_namespace`](#modulesgke_namespace)
- [Configuration & Inputs](#configuration--inputs)
  - [`terraform/core` Inputs & Outputs](#terraformcore-inputs--outputs)
  - [`terraform/environments/dev` Inputs & Outputs](#terraformenvironmentsdev-inputs--outputs)
- [Single-Zone vs. Multi-Zone Optimization](#single-zone-vs-multi-zone-optimization)
- [Dynamic Helm Deployments via `services.yaml`](#dynamic-helm-deployments-via-servicesyaml)
- [Security & Best Practices](#security--best-practices)
- [Troubleshooting & FAQ](#troubleshooting--faq)

---

## Architectural Separation

To prevent blast-radius risks and avoid re-evaluating cluster infrastructure on every application release, the architecture is split into two independent root configurations:

```
┌───────────────────────────────────────────────────────────────────────────────────────────────┐
│                                     GCP INFRASTRUCTURE                                        │
│                                                                                               │
│  TIER 1: terraform/core                                                                       │
│  ┌─────────────────────────────────────────────────────────────────────────────────────────┐  │
│  │ 1. modules/project_services                                                             │  │
│  │    Enables container, compute, iam, logging, monitoring, artifactregistry APIs          │  │
│  │                                                                                         │  │
│  │ 2. modules/vpc                                                                          │  │
│  │    • Custom VPC: gke-dev-cluster-vpc                                                    │  │
│  │    • Subnet: 10.0.0.0/20 (Pods: 10.4.0.0/14, Services: 10.0.32.0/20)                    │  │
│  │    • Cloud Router & Cloud NAT (outbound egress for private nodes)                       │  │
│  │    • Internal firewall rules                                                            │  │
│  │                                                                                         │  │
│  │ 3. modules/gke                                                                          │  │
│  │    • Private cluster (Control plane endpoint: public/authorized, nodes: private only)   │  │
│  │    • Autoscaling node pool (min: 1, max: 3 nodes)                                       │  │
│  │    • Single-zone cost optimization: node_zones = ["us-east1-b"]                         │  │
│  │    • Dedicated minimal-privilege node service account                                   │  │
│  │    • Workload Identity & Calico Network Policy enabled                                  │  │
│  └─────────────────────────────────────────────────────────────────────────────────────────┘  │
│                                              ▲                                                │
│                                              │ data.google_container_cluster                  │
│                                              │ (reads cluster endpoint & CA cert)             │
│  TIER 2: terraform/environments/dev          │                                                │
│  ┌───────────────────────────────────────────┴─────────────────────────────────────────────┐  │
│  │ 1. modules/gke_namespace                                                                │  │
│  │    Provisions the environment namespace (var.namespace, e.g. "news")                    │  │
│  │                                                                                         │  │
│  │ 2. Dynamic Helm Deployments                                                             │  │
│  │    Reads environments/dev/services.yaml and deploys charts:                             │  │
│  │    • news-service (port 3000, 1 replica)                                                │  │
│  │    • weather-service (port 3000, 1 replica)                                             │  │
│  │    All pods deploy into the shared environment namespace.                               │  │
│  └─────────────────────────────────────────────────────────────────────────────────────────┘  │
└───────────────────────────────────────────────────────────────────────────────────────────────┘
```

---

## Directory Structure

```
terraform/
├── .gitignore
├── README.md                          # This documentation file
│
├── global/                            # Global shared resources (Artifact Registry, etc.)
│   ├── main.tf                        # Invokes artifact_registry module
│   ├── variables.tf                   # project_id, location, repository_id
│   ├── outputs.tf                     # repository_url, docker_auth_command
│   ├── versions.tf                    # Google provider configuration
│   ├── terraform.tfvars               # Active global variables (gitignored)
│   └── terraform.tfvars.example
│
├── core/                              # TIER 1: Core cluster & networking infrastructure
│   ├── main.tf                        # Invokes project_services, vpc, and gke modules
│   ├── variables.tf                   # Variables for project, region, cluster, CIDRs, node pool
│   ├── outputs.tf                     # Exports cluster name, endpoint, CA cert, credentials command
│   ├── versions.tf                    # Google provider configuration
│   ├── terraform.tfvars               # Active core variables (gitignored)
│   └── terraform.tfvars.example       # Template for core variables
│
├── environments/
│   └── dev/                           # TIER 2: Application deployment to existing GKE cluster
│       ├── main.tf                    # Dynamically decodes services.yaml, creates namespace & helm releases
│       ├── variables.tf               # project_id, cluster_name, region, namespace, services_config_file
│       ├── outputs.tf                 # Deployed services, namespace name, kubectl port-forward commands
│       ├── versions.tf                # Connects kubernetes and helm providers to existing cluster
│       ├── terraform.tfvars           # Active dev variables (gitignored)
│       └── terraform.tfvars.example   # Template for dev variables
│
└── modules/                           # Reusable, standalone Terraform modules
    ├── project_services/              # Idempotent GCP API enablement
    │   ├── main.tf
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── versions.tf
    ├── vpc/                           # Custom VPC, subnet with secondary ranges, Cloud NAT
    │   ├── main.tf
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── versions.tf
    ├── gke/                           # Private GKE cluster, single/multi-zone node pool, dedicated SA
    │   ├── main.tf
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── versions.tf
    └── gke_namespace/                 # Kubernetes namespace with organizational labels & annotations
        ├── main.tf
        ├── variables.tf
        ├── outputs.tf
        └── versions.tf
```

---

## Prerequisites & Authentication

### CLI Tools

* [Terraform](https://developer.hashicorp.com/terraform/downloads) ≥ 1.5.0
* [Google Cloud SDK (`gcloud`)](https://cloud.google.com/sdk/docs/install) latest
* [kubectl](https://kubernetes.io/docs/tasks/tools/) ≥ 1.28
* [Helm](https://helm.sh/docs/intro/install/) ≥ 3.14

### Google Cloud Authentication

Authenticate with Application Default Credentials:

```bash
gcloud auth login
gcloud auth application-default login
```

### Required GCP IAM Permissions

The identity running `terraform/core` needs the following roles:
* `roles/container.admin` — GKE cluster lifecycle management
* `roles/compute.networkAdmin` — VPC, subnets, and Cloud NAT provisioning
* `roles/iam.serviceAccountAdmin` — Dedicated node service account creation
* `roles/iam.serviceAccountUser` — Assigning the service account to GKE nodes
* `roles/resourcemanager.projectIamAdmin` — Binding IAM roles to the node service account
* `roles/serviceusage.serviceUsageAdmin` — Enabling required Google service APIs

---

## Step-by-Step Execution Workflow

### Step 1: Provision Cluster & Networking (`terraform/core`)

1. Change directory to `core`:
   ```bash
   cd terraform/core
   ```

2. Copy the sample variables and configure your project ID:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```
   Edit `terraform.tfvars`:
   ```hcl
   project_id   = "your-gcp-project-id"
   region       = "us-east1"
   cluster_name = "gke-dev-cluster"
   node_zones   = ["us-east1-b"]  # Single zone for dev to reduce cost
   ```

3. Initialize and apply:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

4. Once apply finishes (~10–12 minutes), configure `kubectl`:
   ```bash
   # Run the command generated in Terraform output:
   gcloud container clusters get-credentials gke-dev-cluster --region us-east1 --project YOUR_PROJECT_ID
   ```

---

### Step 2: Deploy Applications & Namespaces (`terraform/environments/dev`)

1. Change directory to `environments/dev`:
   ```bash
   cd ../environments/dev
   ```

2. Copy and configure variables:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```
   Edit `terraform.tfvars`:
   ```hcl
   project_id   = "your-gcp-project-id"
   region       = "us-east1"
   cluster_name = "gke-dev-cluster"
   namespace    = "news"
   ```

3. Initialize and apply:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

4. Verify deployments on the cluster:
   ```bash
   kubectl get namespaces -l managed-by=terraform
   kubectl get pods -n news
   kubectl get svc -n news
   ```

---

## Terraform Modules Reference

### `modules/project_services`

Enables a specified list of GCP service APIs. Includes `disable_on_destroy = false` to prevent accidental disabling of shared project services during cleanup.

| Input | Type | Default | Description |
|---|---|---|---|
| `project_id` | `string` | — | Target GCP project ID |
| `services` | `list(string)` | — | List of GCP APIs to enable |
| `disable_on_destroy` | `bool` | `false` | Whether to disable APIs on destroy |

---

### `modules/vpc`

Creates a custom VPC, subnets with secondary CIDR ranges for GKE, Cloud Router, and Cloud NAT.

| Input | Type | Default | Description |
|---|---|---|---|
| `project_id` | `string` | — | Target GCP project ID |
| `region` | `string` | — | GCP region |
| `network_name` | `string` | — | VPC network name |
| `subnet_name` | `string` | — | Subnetwork name |
| `subnet_cidr` | `string` | `10.0.0.0/20` | Node IP range |
| `pods_cidr` | `string` | `10.4.0.0/14` | Secondary range for Pods |
| `services_cidr` | `string` | `10.0.32.0/20` | Secondary range for Services |

---

### `modules/gke`

Provisions a private GKE cluster, a managed autoscaling node pool, and a dedicated service account.

| Input | Type | Default | Description |
|---|---|---|---|
| `project_id` | `string` | — | Target GCP project ID |
| `region` | `string` | — | GCP region (control plane spans region) |
| `cluster_name` | `string` | — | GKE cluster name |
| `node_zones` | `list(string)` | `[]` | Specific zones for nodes (`[]` = all regional zones) |
| `min_node_count` | `number` | `1` | Autoscaler minimum nodes per zone |
| `max_node_count` | `number` | `3` | Autoscaler maximum nodes per zone |
| `machine_type` | `string` | `e2-standard-4` | Compute engine machine type |
| `disk_size_gb` | `number` | `100` | Node boot disk size in GB |
| `master_authorized_networks` | `list(object)` | `0.0.0.0/0` | Authorized CIDRs to access Kube API |

---

### `modules/gke_namespace`

Creates a Kubernetes namespace with consistent metadata, labels, and annotations.

| Input | Type | Default | Description |
|---|---|---|---|
| `name` | `string` | — | Namespace name (DNS compliant) |
| `labels` | `map(string)` | `{}` | Additional labels (`managed-by = terraform` auto-added) |
| `annotations` | `map(string)` | `{}` | Metadata annotations |

---

## Configuration & Inputs

### `terraform/core` Inputs & Outputs

#### Key Inputs (`terraform/core/variables.tf`)
* `project_id` *(required)*: Existing GCP project ID.
* `region` *(default: `"us-east1"`)*: Target region (must start with `us-east`).
* `cluster_name` *(default: `"gke-dev-cluster"`)*: Name prefix for cluster and VPC resources.
* `node_zones` *(default: `["us-east1-b"]`)*: Zone(s) where worker nodes are placed.
* `min_node_count` *(default: `1`)* / `max_node_count` *(default: `3`)*: Node autoscaling boundaries.
* `enable_apis` *(default: `true`)*: Auto-enable APIs via Terraform.

#### Outputs (`terraform/core/outputs.tf`)
* `cluster_name`: GKE cluster identifier.
* `cluster_endpoint`: Kubernetes API control plane IP address.
* `cluster_ca_certificate`: Base64 encoded CA certificate.
* `get_credentials_command`: Exact `gcloud` CLI command to configure `kubectl`.

---

### `terraform/environments/dev` Inputs & Outputs

#### Key Inputs (`terraform/environments/dev/variables.tf`)
* `project_id` *(required)*: GCP project ID hosting the existing cluster.
* `cluster_name` *(default: `"gke-dev-cluster"`)*: Existing cluster name.
* `region` *(default: `"us-east1"`)*: Region where the cluster resides.
* `namespace` *(default: `"news"`)*: Kubernetes namespace for deploying the microservices.
* `services_config_file` *(optional)*: Override path to `services.yaml`.

#### Outputs (`terraform/environments/dev/outputs.tf`)
* `namespace`: The created Kubernetes namespace.
* `deployed_services`: Map of deployed Helm releases with versions and status.
* `port_forward_commands`: Ready-to-run `kubectl port-forward` commands for local testing.

---

## Single-Zone vs. Multi-Zone Optimization

In Google Kubernetes Engine, a **regional cluster** maintains control-plane replicas across multiple zones for high availability. By default, node pools also replicate nodes across all zones in the region.

To optimize cloud costs in development:
* The control plane remains regional (`location = var.region`) for resiliency.
* The worker node pool uses `node_zones = ["us-east1-b"]` in `terraform/core`.

| Configuration | `node_zones` | Total Minimum Nodes (`min_node_count = 1`) | Best Used For |
|---|---|---|---|
| **Dev / Test** | `["us-east1-b"]` | **1 Node** (lowest cost) | Development, CI/CD runners |
| **Multi-Zone** | `["us-east1-b", "us-east1-c"]` | **2 Nodes** | Staging / Pre-production |
| **Full Regional** | `[]` (empty list) | **3 Nodes** (1 per zone in `us-east1`) | Production / Maximum HA |

---

## Dynamic Helm Deployments via `services.yaml`

In `terraform/environments/dev`, microservices are declared in [`environments/dev/services.yaml`](file:///Users/sushantbhatnagar/projects/github/docker-k8s/environments/dev/services.yaml):

```yaml
microservices:
  - name: news-service
    version: "0.1.0"

  - name: weather-service
    version: "0.1.0"
```

### How Terraform Processes This:
1. `main.tf` decodes the file using `yamldecode(file(...))`.
2. `module.gke_namespace` creates the target namespace defined by `var.namespace`.
3. `helm_release.services` iterates over each service with `for_each`, targeting the respective chart directory in `../../../../helm/<name>` and deploying it into the namespace.

---

## Security & Best Practices

1. **VPC-Native Private Cluster**: Nodes have private RFC 1918 IP addresses only and cannot be accessed directly from the public internet.
2. **Egress via Cloud NAT**: Outbound internet traffic (e.g. package updates, external APIs) is translated through Google Cloud NAT with error logging.
3. **Dedicated Service Account**: GKE nodes use a custom service account granting only:
   * `roles/logging.logWriter`
   * `roles/monitoring.metricWriter`
   * `roles/monitoring.viewer`
   * `roles/stackdriver.resourceMetadata.writer`
   * `roles/artifactregistry.reader`
4. **Workload Identity**: Workload Identity is enabled (`<project-id>.svc.id.goog`) to eliminate the need for storing static GCP service account keys in Kubernetes Secrets.
5. **Hardened Nodes**: Shielded GKE Nodes with Secure Boot and integrity monitoring are enabled.
6. **Network Policy**: Calico network policy enforcement is active on the cluster.

---

## Troubleshooting & FAQ

### Permission Denied on `serviceusage.services.list` or `serviceusage.services.enable`
* **Cause**: Your GCP user account or service account lacks `roles/serviceusage.serviceUsageAdmin`.
* **Fix**: Set `enable_apis = false` in `terraform/core/terraform.tfvars`, and enable the APIs manually with `gcloud`:
  ```bash
  gcloud services enable container.googleapis.com compute.googleapis.com \
    iam.googleapis.com logging.googleapis.com monitoring.googleapis.com \
    artifactregistry.googleapis.com --project=YOUR_PROJECT_ID
  ```

### Pods in `ImagePullBackOff` when Using Local Images
* **Cause**: GKE nodes running in the cloud cannot reach your local machine's Docker daemon.
* **Fix**: Push your locally built images to Google Artifact Registry:
  ```bash
  gcloud auth configure-docker us-east1-docker.pkg.dev
  docker tag news-service:local us-east1-docker.pkg.dev/YOUR_PROJECT/news-service/news-service:0.1.0
  docker push us-east1-docker.pkg.dev/YOUR_PROJECT/news-service/news-service:0.1.0
  ```
  Update `image.repository` in `environments/dev/services.yaml` and re-run `terraform apply`.

### Destroying Resources Cleanly
To tear down resources without dependency deadlocks:
1. First, destroy application releases in dev:
   ```bash
   cd terraform/environments/dev
   terraform destroy
   ```
2. Then, destroy core cluster and networking:
   ```bash
   cd ../../core
   terraform destroy
   ```
