/**
 * Mock News Data
 * Simulates a database of news articles.
 */

const news = [
  {
    id: "1",
    title: "GKE Autopilot Now Supports GPU Workloads",
    summary:
      "Google Kubernetes Engine Autopilot has expanded support for GPU-based workloads, enabling ML teams to run training jobs without managing node pools.",
    category: "Technology",
    author: "Priya Sharma",
    publishedAt: "2026-11-25T08:00:00Z",
    source: "Cloud Weekly",
    imageUrl: "https://picsum.photos/seed/gke/800/400",
    tags: ["GKE", "Kubernetes", "GPU", "ML"],
  },
  {
    id: "2",
    title: "Terraform 2.0 Brings Native Testing Framework",
    summary:
      "HashiCorp announces Terraform 2.0 with a built-in testing framework, making infrastructure unit tests a first-class citizen in the IaC workflow.",
    category: "DevOps",
    author: "Alex Rivera",
    publishedAt: "2026-11-24T10:30:00Z",
    source: "DevOps Digest",
    imageUrl: "https://picsum.photos/seed/terraform/800/400",
    tags: ["Terraform", "IaC", "DevOps", "Testing"],
  },
  {
    id: "3",
    title: "OpenAI Releases o3 Model for Enterprise API",
    summary:
      "OpenAI makes o3 available through its enterprise API, promising a 40% reduction in hallucinations and improved reasoning on complex tasks.",
    category: "AI",
    author: "Sandra Lee",
    publishedAt: "2026-11-23T14:15:00Z",
    source: "AI Insider",
    imageUrl: "https://picsum.photos/seed/openai/800/400",
    tags: ["OpenAI", "LLM", "AI", "Enterprise"],
  },
  {
    id: "4",
    title: "Helm 4.0 Ships with OCI Registry as Default",
    summary:
      "The Helm project officially ships version 4.0, deprecating the classic chart repository format in favour of OCI-compliant registries.",
    category: "DevOps",
    author: "Marcus Johnson",
    publishedAt: "2026-11-22T09:00:00Z",
    source: "CNCF Blog",
    imageUrl: "https://picsum.photos/seed/helm/800/400",
    tags: ["Helm", "Kubernetes", "OCI", "CNCF"],
  },
  {
    id: "5",
    title: "Node.js 24 LTS Released with Native TypeScript Support",
    summary:
      "Node.js 24 enters LTS with experimental native TypeScript stripping, reducing the need for separate build steps in many server-side projects.",
    category: "Technology",
    author: "Nina Patel",
    publishedAt: "2026-11-21T11:45:00Z",
    source: "Node Weekly",
    imageUrl: "https://picsum.photos/seed/nodejs/800/400",
    tags: ["NodeJS", "TypeScript", "LTS", "JavaScript"],
  },
  {
    id: "6",
    title: "Docker Desktop 5 Introduces Dev Environments v2",
    summary:
      "Docker Desktop 5 ships with an overhauled Dev Environments feature that integrates with VS Code and JetBrains IDEs for one-click workspace setup.",
    category: "DevOps",
    author: "Carlos Mendes",
    publishedAt: "2026-11-20T07:30:00Z",
    source: "Docker Blog",
    imageUrl: "https://picsum.photos/seed/docker/800/400",
    tags: ["Docker", "DevEnv", "IDE", "Containers"],
  },
];

module.exports = { news };
