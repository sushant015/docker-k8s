"use strict";

const express = require("express");
const helmet = require("helmet");
const cors = require("cors");
const morgan = require("morgan");

const weatherRouter = require("./routes/weather");

const app = express();
const PORT = process.env.PORT || 3000;
const SERVICE_NAME = process.env.SERVICE_NAME || "weather-service";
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
    description: "Weather microservice – mock weather & forecast API",
    endpoints: {
      health: "/healthz",
      readiness: "/readyz",
      allWeather: "/api/weather",
      byCity: "/api/weather/:city",
      alerts: "/api/weather/alerts/current"
    }
  });
});

// ── Routes ────────────────────────────────────────────────────────────────────
app.use("/api/weather", weatherRouter);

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

module.exports = app;
