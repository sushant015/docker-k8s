# GKE Private Cluster – Terraform

> Reusable, production-grade Terraform modules to provision a **VPC-native, private GKE cluster** in an **existing GCP project** within the `us-east` region.

---

## Table of Contents

- [Architecture](#architecture)
- [Directory Structure](#directory-structure)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Module Reference](#module-reference)
  - [VPC Module](#vpc-module)
  - [GKE Module](#gke-module)
- [Input Variables (dev environment)](#input-variables-dev-environment)
- [Outputs](#outputs)
- [Security Highlights](#security-highlights)
- [CIDR Planning](#cidr-planning)
- [Adding More Environments](#adding-more-environments)
- [Linting & Validation](#linting--validation)

---

## Architecture

```
┌────────────────────────────────────────────────────────────┐
│  Existing GCP Project (project_id)                         │
│                                                            │
│  Step 1 ── project_services module                         │
│            Enables required GCP APIs                       │
│                       │                                    │
│                   depends_on                               │
│                  ┌────┴─────┐                              │
│                  ▼          ▼                              │
│  Step 2 ── VPC module    GKE module                        │
│                                                            │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  VPC Network (gke-dev-cluster-vpc)                   │  │
│  │                                                      │  │
│  │  ┌────────────────────────────────────────────────┐  │  │
│  │  │  Subnet (gke-dev-cluster-subnet) 10.0.0.0/20   │  │  │
│  │  │  ├─ Pod CIDR (secondary)    10.4.0.0/14        │  │  │
│  │  │  └─ Service CIDR (secondary) 10.0.32.0/20      │  │  │
│  │  └────────────────────────────────────────────────┘  │  │
│  │                                                      │  │
│  │  Cloud Router + Cloud NAT (outbound for nodes)       │  │
│  │                                                      │  │
│  │  ┌────────────────────────────────────────────────┐  │  │
│  │  │  Private GKE Cluster (us-east1)                │  │  │
│  │  │  ├─ Private nodes (no public IPs)              │  │  │
│  │  │  ├─ Public control-plane endpoint              │  │  │
│  │  │  ├─ Workload Identity enabled                  │  │  │
│  │  │  ├─ Binary Authorization                       │  │  │
│  │  │  ├─ Calico network policy                      │  │  │
│  │  │  └─ Managed Prometheus                         │  │  │
│  │  │                                                │  │  │
│  │  │  Node Pool (e2-standard-4, min 1 / max 3)      │  │  │
│  │  │  ├─ Auto-repair & auto-upgrade                 │  │  │
│  │  │  ├─ Shielded VMs (Secure Boot + vTPM)          │  │  │
│  │  │  └─ Dedicated node service account             │  │  │
│  │  └────────────────────────────────────────────────┘  │  │
│  └──────────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────────┘
```

---

## Directory Structure

```
terraform/
├── .gitignore
├── README.md
│
├── modules/
│   ├── project_services/     # Reusable: enable GCP APIs on an existing project
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   └── versions.tf
│   │
│   ├── vpc/                  # Reusable: VPC + Subnet + NAT module
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   └── versions.tf
│   │
│   └── gke/                  # Reusable: GKE private cluster + node pool module
│       ├── main.tf
│       ├── variables.tf
│       ├── outputs.tf
│       └── versions.tf
│
└── environments/
    └── dev/                  # Dev environment (wires all three modules)
        ├── main.tf
        ├── variables.tf
        ├── outputs.tf
        ├── versions.tf
        └── terraform.tfvars.example
```

---

## Prerequisites

| Tool | Minimum version |
|------|----------------|
| [Terraform](https://developer.hashicorp.com/terraform/downloads) | ≥ 1.5.0 |
| [gcloud CLI](https://cloud.google.com/sdk/docs/install) | latest |
| Google provider | ≥ 5.0, < 7.0 |

> [!NOTE]
> GCP APIs are now enabled **automatically by Terraform** via the `project_services` module.
> You no longer need to run `gcloud services enable` manually — just ensure the identity
> running Terraform has `serviceusage.services.enable` permission (included in `roles/serviceusage.serviceUsageAdmin`).

**IAM permissions** – the identity running Terraform needs at minimum:
- `roles/container.admin`
- `roles/compute.networkAdmin`
- `roles/iam.serviceAccountAdmin`
- `roles/iam.serviceAccountUser`
- `roles/resourcemanager.projectIamAdmin`
- `roles/serviceusage.serviceUsageAdmin` ← **required** to enable APIs

---

## Quick Start

```bash
# 1. Authenticate
gcloud auth application-default login

# 2. Enter the dev environment
cd terraform/environments/dev

# 3. Configure variables
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars — set project_id at minimum

# 4. Initialise Terraform
terraform init

# 5. Preview changes
terraform plan

# 6. Apply
terraform apply
```

After a successful apply, configure kubectl:

```bash
# The exact command is also printed as a Terraform output
gcloud container clusters get-credentials gke-dev-cluster \
  --region us-east1 \
  --project YOUR_PROJECT_ID
```

**To destroy all resources:**

```bash
terraform destroy
```

---

## Module Reference

### Project Services Module

**Path:** `modules/project_services`

Enables a configurable list of GCP APIs on an existing project using `google_project_service`. All downstream modules (`vpc`, `gke`) declare `depends_on = [module.project_services]` so resources are never created before their APIs are active.

| Input | Type | Default | Description |
|-------|------|---------|-------------|
| `project_id` | `string` | — | GCP project ID |
| `services` | `list(string)` | — | API service names to enable |
| `disable_on_destroy` | `bool` | `false` | Disable APIs on `terraform destroy` |

| Output | Description |
|--------|-------------|
| `enabled_apis` | List of enabled API names |
| `services_ready` | Dependency handle for `depends_on` |

**Default API list (dev environment):**

```
compute.googleapis.com
container.googleapis.com
iam.googleapis.com
cloudresourcemanager.googleapis.com
logging.googleapis.com
monitoring.googleapis.com
stackdriver.googleapis.com
artifactregistry.googleapis.com
servicenetworking.googleapis.com
```

---

### VPC Module

**Path:** `modules/vpc`

Creates a custom-mode VPC, a GKE-ready subnet with two secondary ranges (pods & services), a Cloud Router, Cloud NAT, and a firewall rule for internal traffic.

| Input | Type | Default | Description |
|-------|------|---------|-------------|
| `project_id` | `string` | — | GCP project ID |
| `region` | `string` | — | GCP region |
| `network_name` | `string` | — | VPC network name |
| `subnet_name` | `string` | — | GKE subnet name |
| `subnet_cidr` | `string` | `10.0.0.0/20` | Primary subnet CIDR |
| `pods_range_name` | `string` | `pods` | Pod secondary range name |
| `pods_cidr` | `string` | `10.4.0.0/14` | Pod secondary CIDR |
| `services_range_name` | `string` | `services` | Services secondary range name |
| `services_cidr` | `string` | `10.0.32.0/20` | Services secondary CIDR |

| Output | Description |
|--------|-------------|
| `network_name` | VPC network name |
| `network_self_link` | VPC self-link |
| `subnet_name` | Subnet name |
| `subnet_self_link` | Subnet self-link |
| `pods_range_name` | Pod range name |
| `services_range_name` | Services range name |

---

### GKE Module

**Path:** `modules/gke`

Creates a private GKE cluster (removes the default node pool) and a separately managed node pool with cluster autoscaler enabled.

| Input | Type | Default | Description |
|-------|------|---------|-------------|
| `project_id` | `string` | — | GCP project ID |
| `region` | `string` | — | GCP region |
| `cluster_name` | `string` | — | Cluster name |
| `network_name` | `string` | — | VPC network name |
| `subnet_name` | `string` | — | Subnet name |
| `pods_range_name` | `string` | — | Secondary range for pods |
| `services_range_name` | `string` | — | Secondary range for services |
| `min_node_count` | `number` | `1` | Min nodes (autoscaler) |
| `max_node_count` | `number` | `3` | Max nodes (autoscaler) |
| `machine_type` | `string` | `e2-standard-4` | Node machine type |
| `disk_size_gb` | `number` | `100` | Node boot disk size |
| `release_channel` | `string` | `REGULAR` | GKE release channel |
| `master_authorized_networks` | `list(object)` | `0.0.0.0/0` | Control-plane allowlist |
| `labels` | `map(string)` | `{}` | Resource labels |

| Output | Description |
|--------|-------------|
| `cluster_name` | Cluster name |
| `cluster_id` | Cluster unique ID |
| `cluster_endpoint` | *(sensitive)* API server IP |
| `cluster_ca_certificate` | *(sensitive)* CA cert |
| `cluster_location` | Region |
| `node_pool_name` | Node pool name |
| `node_service_account_email` | Node SA email |
| `get_credentials_command` | gcloud command for kubeconfig |

---

## Input Variables (dev environment)

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `project_id` | ✅ | — | Existing GCP project ID |
| `gcp_services` | | *(9 APIs)* | List of GCP APIs to enable |
| `region` | | `us-east1` | GCP region (must start with `us-east`) |
| `cluster_name` | | `gke-dev-cluster` | Cluster & resource name prefix |
| `release_channel` | | `REGULAR` | `RAPID` / `REGULAR` / `STABLE` |
| `min_node_count` | | `1` | Autoscaler minimum |
| `max_node_count` | | `3` | Autoscaler maximum |
| `machine_type` | | `e2-standard-4` | Node machine type |
| `disk_size_gb` | | `100` | Node boot disk (GB) |
| `subnet_cidr` | | `10.0.0.0/20` | Primary subnet |
| `pods_cidr` | | `10.4.0.0/14` | Pod CIDR |
| `services_cidr` | | `10.0.32.0/20` | Service CIDR |
| `master_authorized_networks` | | `0.0.0.0/0` | API server allowlist |
| `labels` | | `{env=dev, ...}` | Resource labels |

---

## Outputs

After `terraform apply`, the following outputs are available:

| Output | Description |
|--------|-------------|
| `enabled_apis` | List of GCP APIs enabled on the project |
| `cluster_name` | GKE cluster name |
| `cluster_location` | Region |
| `cluster_endpoint` | *(sensitive)* API endpoint |
| `node_pool_name` | Node pool name |
| `node_service_account_email` | Node SA email |
| `network_name` | VPC network name |
| `subnet_name` | GKE subnet name |
| `get_credentials_command` | gcloud kubeconfig command |

View them with:

```bash
terraform output
terraform output -raw get_credentials_command
```

---

## Security Highlights

| Feature | Detail |
|---------|--------|
| **Private nodes** | No public IPs on worker nodes |
| **Cloud NAT** | Nodes reach internet via NAT (no ingress) |
| **Workload Identity** | Pods use GCP SAs without key files |
| **Shielded VMs** | Secure Boot + integrity monitoring on all nodes |
| **Binary Authorization** | Only authorised images can run |
| **Network Policy (Calico)** | Enforce pod-to-pod traffic rules |
| **Dedicated node SA** | Minimal-privilege service account per cluster |
| **Legacy metadata disabled** | `disable-legacy-endpoints = true` |
| **Legacy auth disabled** | No basic auth or client certificates |

> [!WARNING]
> `master_authorized_networks` defaults to `0.0.0.0/0` for initial convenience. **Restrict this to your corporate egress IP(s) before deploying to production.**

---

## CIDR Planning

Default non-overlapping ranges:

| Range | CIDR | Hosts |
|-------|------|-------|
| Node subnet | `10.0.0.0/20` | 4 094 |
| Pods | `10.4.0.0/14` | 262 144 |
| Services | `10.0.32.0/20` | 4 094 |
| Master | `172.16.0.0/28` | *(internal)* |

---

## Adding More Environments

To add a `staging` environment, copy the `dev` folder:

```bash
cp -r terraform/environments/dev terraform/environments/staging
```

Then update `terraform/environments/staging/terraform.tfvars.example` with staging-specific values (different project, CIDR ranges, node sizes, etc.) and ensure state isolation via a unique GCS backend prefix.

---

## Linting & Validation

```bash
# Format check
terraform fmt -check -recursive terraform/

# Validate (after init)
cd terraform/environments/dev && terraform validate

# Optional: tflint
tflint --init && tflint --recursive
```

---

## Input Validation & Check Blocks

Terraform `variable` validation blocks can only reference their **own** variable.  
Cross-variable constraints (e.g. `max >= min`) are enforced with a [`check` block](https://developer.hashicorp.com/terraform/language/checks) in `modules/gke/main.tf`, which requires **Terraform ≥ 1.5**.

```hcl
# modules/gke/main.tf
check "node_pool_count_range" {
  assert {
    condition     = var.max_node_count >= var.min_node_count
    error_message = "max_node_count (${var.max_node_count}) must be >= min_node_count (${var.min_node_count})."
  }
}
```

| Validation type | Where | Can reference other vars? |
|----------------|-------|--------------------------|
| `variable { validation {} }` | `variables.tf` | ❌ Self only |
| `check { assert {} }` | `main.tf` (≥ 1.5) | ✅ Any local/var |

> [!NOTE]
> `check` blocks produce a **warning** (not a hard error) by default. Use `-check-error` or CI policy enforcement to treat them as failures.

---

## Remote State (Recommended)

Uncomment and configure the GCS backend in `environments/dev/versions.tf`:

```hcl
backend "gcs" {
  bucket = "your-tf-state-bucket"
  prefix = "gke/dev"
}
```

Create the bucket first:

```bash
gsutil mb -p YOUR_PROJECT_ID -l us-east1 gs://your-tf-state-bucket
gsutil versioning set on gs://your-tf-state-bucket
```
