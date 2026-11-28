# Microservices — Docker Build & Artifact Registry Guide

This directory contains standalone microservices packaged with multi-stage Dockerfiles.

## Services Overview

| Service | Description | Internal Port | Local Port | Health Endpoint | Default Version |
|---|---|---|---|---|---|
| **`news-service`** | Mock tech news API | `3000` | `3000` | `GET /healthz` | `0.1.0` |
| **`weather-service`** | Mock weather & forecast API | `3000` | `3001` | `GET /healthz` | `0.1.0` |

---

## 1. Create Artifact Registry (One-time Setup)

Before pushing images, provision the Artifact Registry repository using Terraform:

```bash
cd /Users/sushantbhatnagar/projects/github/docker-k8s/terraform/global

terraform init
terraform apply
```
This provisions a Docker repository at:
`us-east1-docker.pkg.dev/<PROJECT_ID>/microservices`

---

## 2. Authenticate Docker with Artifact Registry

Run once on your workstation to allow Docker to push to GCP:

```bash
gcloud auth configure-docker us-east1-docker.pkg.dev
```

---

## 3. Build & Push Docker Images with `0.1.0` Tag

Set your project variables:
```bash
PROJECT_ID="project-37b75b67-15f0-41f2-8d5"  # replace with your GCP project ID
REGION="us-east1"
REGISTRY="${REGION}-docker.pkg.dev/${PROJECT_ID}/microservices"
VERSION="0.1.0"
```

### Option A: Build and Push Both Services in One Command

> **Important (Apple Silicon / Mac M-series)**: GKE nodes run on `linux/amd64` (x86_64). You must pass `--platform linux/amd64` when building on an ARM-based Mac so that GKE nodes can execute the container.

```bash
cd /Users/sushantbhatnagar/projects/github/docker-k8s/services

# 1. Build images directly tagged for Artifact Registry (linux/amd64 for GKE)
docker build --platform linux/amd64 -t ${REGISTRY}/news-service:${VERSION} ./news-service && \
docker build --platform linux/amd64 -t ${REGISTRY}/weather-service:${VERSION} ./weather-service

# 2. Push both images to Artifact Registry
docker push ${REGISTRY}/news-service:${VERSION} && \
docker push ${REGISTRY}/weather-service:${VERSION}
```

### Option B: Build and Push Individually

#### `news-service`
```bash
cd /Users/sushantbhatnagar/projects/github/docker-k8s/services/news-service

# Build with 0.1.0 tag for linux/amd64
docker build --platform linux/amd64 -t ${REGISTRY}/news-service:0.1.0 .

# Push to Artifact Registry
docker push ${REGISTRY}/news-service:0.1.0
```

#### `weather-service`
```bash
cd /Users/sushantbhatnagar/projects/github/docker-k8s/services/weather-service

# Build with 0.1.0 tag for linux/amd64
docker build --platform linux/amd64 -t ${REGISTRY}/weather-service:0.1.0 .

# Push to Artifact Registry
docker push ${REGISTRY}/weather-service:0.1.0
```

---

## 4. Deploy to GKE via Terraform

Once images are pushed to Artifact Registry, GKE worker nodes can pull them without `ImagePullBackOff` errors:

```bash
cd /Users/sushantbhatnagar/projects/github/docker-k8s/terraform/environments/dev

terraform plan
terraform apply
```

---

## 5. Local Container Testing (Optional)

You can also test containers locally without pushing to GCP:

```bash
# Run containers locally
docker run -d --name news-service-local -p 3000:3000 ${REGISTRY}/news-service:0.1.0
docker run -d --name weather-service-local -p 3001:3000 ${REGISTRY}/weather-service:0.1.0

# Verify endpoints
curl http://localhost:3000/api/news
curl http://localhost:3001/api/weather

# Clean up local containers
docker rm -f news-service-local weather-service-local
```
