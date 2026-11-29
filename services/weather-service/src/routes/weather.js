const express = require("express");
const router = express.Router();
const { weatherReports, alerts } = require("../data/mockWeather");

const NEWS_SERVICE_URL = process.env.NEWS_SERVICE_URL || "http://news-service";
const NEWS_SERVICE_TIMEOUT_MS = parseInt(process.env.NEWS_SERVICE_TIMEOUT_MS, 10) || 3000;

/**
 * Internal HTTP helper to call news-service over in-cluster Kubernetes DNS.
 */
async function fetchFromNewsService(path) {
  const url = `${NEWS_SERVICE_URL.replace(/\/+$/, "")}${path}`;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), NEWS_SERVICE_TIMEOUT_MS);
  try {
    const res = await fetch(url, { signal: controller.signal });
    if (!res.ok) {
      throw new Error(`News service returned HTTP ${res.status}: ${res.statusText}`);
    }
    return await res.json();
  } finally {
    clearTimeout(timer);
  }
}

/**
 * GET /api/weather
 * Returns all city weather reports. Supports ?country= and ?condition= filters.
 */
router.get("/", (req, res) => {
  let result = [...weatherReports];
  const { country, condition } = req.query;

  if (country) {
    result = result.filter(
      (w) => w.country.toLowerCase() === country.toLowerCase()
    );
  }

  if (condition) {
    result = result.filter((w) =>
      w.condition.toLowerCase().includes(condition.toLowerCase())
    );
  }

  res.json({
    success: true,
    total: result.length,
    data: result
  });
});

/**
 * GET /api/weather/alerts/current
 * Returns active weather alerts.
 */
router.get("/alerts/current", (req, res) => {
  res.json({
    success: true,
    total: alerts.length,
    data: alerts
  });
});

/**
 * GET /api/weather/internal/news-health
 * Diagnostic endpoint: checks direct HTTP connectivity from weather-service to news-service.
 */
router.get("/internal/news-health", async (_req, res) => {
  const startTime = Date.now();
  try {
    const health = await fetchFromNewsService("/healthz");
    const latencyMs = Date.now() - startTime;
    res.json({
      success: true,
      service: "weather-service",
      connectedTo: "news-service",
      targetUrl: NEWS_SERVICE_URL,
      latencyMs,
      upstreamResponse: health
    });
  } catch (err) {
    const latencyMs = Date.now() - startTime;
    res.status(503).json({
      success: false,
      service: "weather-service",
      connectedTo: "news-service",
      targetUrl: NEWS_SERVICE_URL,
      latencyMs,
      error: err.message
    });
  }
});

/**
 * GET /api/weather/:city/with-news
 * Inter-service communication endpoint:
 * Returns weather report for a city along with latest headlines fetched from news-service.
 */
router.get("/:city/with-news", async (req, res) => {
  const query = req.params.city.toLowerCase();
  const report = weatherReports.find(
    (w) => w.city.toLowerCase() === query || w.id.toLowerCase() === query
  );

  if (!report) {
    return res.status(404).json({
      success: false,
      message: `Weather data for city '${req.params.city}' not found.`
    });
  }

  const startTime = Date.now();
  let newsArticles = [];
  let newsError = null;

  try {
    const newsResponse = await fetchFromNewsService("/api/news?limit=3");
    newsArticles = newsResponse.data || [];
  } catch (err) {
    console.warn(`[weather-service] News service call failed: ${err.message}`);
    newsError = {
      message: err.message,
      targetUrl: `${NEWS_SERVICE_URL}/api/news?limit=3`
    };
  }

  const latencyMs = Date.now() - startTime;

  res.json({
    success: true,
    service: "weather-service",
    interServiceCommunication: {
      targetService: "news-service",
      targetUrl: NEWS_SERVICE_URL,
      status: newsError ? "degraded" : "connected",
      latencyMs,
      error: newsError
    },
    weather: report,
    latestNews: newsArticles
  });
});

/**
 * GET /api/weather/:city
 * Returns current weather and forecast for a specific city.
 */
router.get("/:city", (req, res) => {
  const query = req.params.city.toLowerCase();
  const report = weatherReports.find(
    (w) => w.city.toLowerCase() === query || w.id.toLowerCase() === query
  );

  if (!report) {
    return res.status(404).json({
      success: false,
      message: `Weather data for city '${req.params.city}' not found.`
    });
  }

  res.json({ success: true, data: report });
});

module.exports = router;
