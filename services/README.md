# Microservices — Local Docker Build Guide

This directory contains standalone microservices that run inside the Kubernetes cluster or locally via Docker.

## Services Overview

| Service | Description | Internal Port | Local Port | Health Endpoint |
|---|---|---|---|---|
| **`news-service`** | Mock tech news API | `3000` | `3000` | `GET /healthz` |
| **`weather-service`** | Mock weather & forecast API | `3000` | `3001` | `GET /healthz` |

---

## 1. Build Docker Images Locally

Run these commands from the `services/` directory:

### Build `news-service`
```bash
cd /Users/sushantbhatnagar/projects/github/docker-k8s/services/news-service

# Build local tag
docker build -t news-service:local .

# Also tag with chart version if needed
docker build -t news-service:0.1.0 .
```

### Build `weather-service`
```bash
cd /Users/sushantbhatnagar/projects/github/docker-k8s/services/weather-service

# Build local tag
docker build -t weather-service:local .

# Also tag with chart version if needed
docker build -t weather-service:0.1.0 .
```

### Or build both in one command (from `services/` directory)
```bash
cd /Users/sushantbhatnagar/projects/github/docker-k8s/services

docker build -t news-service:local ./news-service && \
docker build -t weather-service:local ./weather-service
```

---

## 2. Test Containers Locally

Run both containers on your machine:

```bash
# Run news-service on host port 3000
docker run -d --name news-service-local -p 3000:3000 news-service:local

# Run weather-service on host port 3001
docker run -d --name weather-service-local -p 3001:3000 weather-service:local
```

### Verify Endpoints:
```bash
# news-service
curl http://localhost:3000/healthz
curl http://localhost:3000/api/news
curl http://localhost:3000/api/news/categories/all

# weather-service
curl http://localhost:3001/healthz
curl http://localhost:3001/api/weather
curl http://localhost:3001/api/weather/London
curl http://localhost:3001/api/weather/alerts/current
```

### Stop Local Containers:
```bash
docker rm -f news-service-local weather-service-local
```

---

## 3. Using Local Images in Kubernetes

The Helm charts in `helm/` are configured with:
- `image.repository: news-service` (or `weather-service`)
- `image.tag: "local"`
- `image.pullPolicy: IfNotPresent`

### If using Docker Desktop / Minikube / Kind:
Local images are directly accessible by Kubernetes! No registry push is needed.
- **Docker Desktop Kubernetes**: Images built with `docker build` are immediately available.
- **Kind**: Load images into cluster:
  ```bash
  kind load docker-image news-service:local
  kind load docker-image weather-service:local
  ```
- **Minikube**: Build inside minikube's Docker daemon:
  ```bash
  eval $(minikube docker-env)
  docker build -t news-service:local ./news-service
  docker build -t weather-service:local ./weather-service
  ```

### If deploying to remote GKE cluster:
Nodes on GKE cannot access your local laptop's Docker daemon directly unless pushed to a registry:
```bash
PROJECT_ID="your-gcp-project-id"
REGION="us-east1"

# Configure auth
gcloud auth configure-docker ${REGION}-docker.pkg.dev

# Tag images
docker tag news-service:local ${REGION}-docker.pkg.dev/${PROJECT_ID}/news-service/news-service:local
docker tag weather-service:local ${REGION}-docker.pkg.dev/${PROJECT_ID}/weather-service/weather-service:local

# Push images
docker push ${REGION}-docker.pkg.dev/${PROJECT_ID}/news-service/news-service:local
docker push ${REGION}-docker.pkg.dev/${PROJECT_ID}/weather-service/weather-service:local
```
Then update `environments/dev/services.yaml` with the repository path if needed, or keep `news-service:local` for local Kubernetes.
