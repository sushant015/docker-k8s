"use strict";

const express = require("express");
const helmet = require("helmet");
const cors = require("cors");
const morgan = require("morgan");

const newsRouter = require("./routes/news");

const app = express();
const PORT = process.env.PORT || 3000;
const SERVICE_NAME = process.env.SERVICE_NAME || "news-service";
const VERSION = process.env.npm_package_version || "1.0.0";

// ── Middleware ────────────────────────────────────────────────────────────────
app.use(helmet());
app.use(cors());
app.use(morgan("combined"));
app.use(express.json());

// ── Health & readiness probes (used by Kubernetes) ────────────────────────────
app.get("/healthz", (_req, res) => {
  res.status(200).json({ status: "ok", service: SERVICE_NAME });
});

app.get("/readyz", (_req, res) => {
  res.status(200).json({ status: "ready", service: SERVICE_NAME });
});

// ── Info endpoint ─────────────────────────────────────────────────────────────
app.get("/", (_req, res) => {
  res.json({
    service: SERVICE_NAME,
    version: VERSION,
    description: "News microservice – mock news articles API with inter-service weather integration",
    endpoints: {
      health: "/healthz",
      readiness: "/readyz",
      news: "/api/news",
      newsById: "/api/news/:id",
      categories: "/api/news/categories/all",
      newsWithWeather: "/api/news/with-weather?city=Tokyo",
      articleWithWeather: "/api/news/:id/with-weather",
      weatherHealthCheck: "/api/news/internal/weather-health",
    },
    internalCommunication: {
      targetService: "weather-service",
      configuredUrl: process.env.WEATHER_SERVICE_URL || "http://weather-service",
    },
  });
});

// ── Routes ────────────────────────────────────────────────────────────────────
app.use("/api/news", newsRouter);

// ── 404 handler ───────────────────────────────────────────────────────────────
app.use((_req, res) => {
  res.status(404).json({ success: false, message: "Route not found" });
});

// ── Global error handler ──────────────────────────────────────────────────────
app.use((err, _req, res, _next) => {
  console.error(err.stack);
  res.status(500).json({ success: false, message: "Internal server error" });
});

// ── Start ─────────────────────────────────────────────────────────────────────
if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`[${SERVICE_NAME}] v${VERSION} listening on port ${PORT}`);
  });
}

module.exports = app; // exported for testing
