const express = require("express");
const router = express.Router();
const { news } = require("../data/mockNews");

const WEATHER_SERVICE_URL = process.env.WEATHER_SERVICE_URL || "http://weather-service";
const WEATHER_SERVICE_TIMEOUT_MS = parseInt(process.env.WEATHER_SERVICE_TIMEOUT_MS, 10) || 3000;

/**
 * Internal HTTP helper to call weather-service over in-cluster Kubernetes DNS.
 */
async function fetchFromWeatherService(path) {
  const url = `${WEATHER_SERVICE_URL.replace(/\/+$/, "")}${path}`;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), WEATHER_SERVICE_TIMEOUT_MS);
  try {
    const res = await fetch(url, { signal: controller.signal });
    if (!res.ok) {
      throw new Error(`Weather service returned HTTP ${res.status}: ${res.statusText}`);
    }
    return await res.json();
  } finally {
    clearTimeout(timer);
  }
}

/**
 * GET /api/news
 * Returns all news articles with optional ?category and ?limit filters.
 */
router.get("/", (req, res) => {
  let result = [...news];
  const { category, limit, tag } = req.query;

  if (category) {
    result = result.filter(
      (n) => n.category.toLowerCase() === category.toLowerCase()
    );
  }

  if (tag) {
    result = result.filter((n) =>
      n.tags.some((t) => t.toLowerCase() === tag.toLowerCase())
    );
  }

  if (limit) {
    const count = parseInt(limit, 10);
    if (!isNaN(count) && count > 0) {
      result = result.slice(0, count);
    }
  }

  res.json({
    success: true,
    total: result.length,
    data: result,
  });
});

/**
 * GET /api/news/categories/all
 * Returns the distinct list of categories.
 */
router.get("/categories/all", (req, res) => {
  const categories = [...new Set(news.map((n) => n.category))];
  res.json({ success: true, data: categories });
});

/**
 * GET /api/news/internal/weather-health
 * Diagnostic endpoint: checks direct HTTP connectivity from news-service to weather-service.
 */
router.get("/internal/weather-health", async (_req, res) => {
  const startTime = Date.now();
  try {
    const health = await fetchFromWeatherService("/healthz");
    const latencyMs = Date.now() - startTime;
    res.json({
      success: true,
      service: "news-service",
      connectedTo: "weather-service",
      targetUrl: WEATHER_SERVICE_URL,
      latencyMs,
      upstreamResponse: health,
    });
  } catch (err) {
    const latencyMs = Date.now() - startTime;
    res.status(503).json({
      success: false,
      service: "news-service",
      connectedTo: "weather-service",
      targetUrl: WEATHER_SERVICE_URL,
      latencyMs,
      error: err.message,
    });
  }
});

/**
 * GET /api/news/with-weather
 * Inter-service communication endpoint:
 * Fetches news articles and enriches the response with real-time weather and active alerts
 * queried directly from weather-service over the Kubernetes internal network.
 * Supports query params: ?city= (default: "New York"), ?category=, ?limit=
 */
router.get("/with-weather", async (req, res) => {
  const city = req.query.city || "New York";
  let articles = [...news];
  const { category, limit } = req.query;

  if (category) {
    articles = articles.filter(
      (n) => n.category.toLowerCase() === category.toLowerCase()
    );
  }

  if (limit) {
    const count = parseInt(limit, 10);
    if (!isNaN(count) && count > 0) {
      articles = articles.slice(0, count);
    }
  }

  const startTime = Date.now();
  let weatherData = null;
  let weatherAlerts = null;
  let weatherError = null;

  try {
    const [cityWeatherRes, alertsRes] = await Promise.all([
      fetchFromWeatherService(`/api/weather/${encodeURIComponent(city)}`),
      fetchFromWeatherService("/api/weather/alerts/current").catch(() => ({ data: [] })),
    ]);
    weatherData = cityWeatherRes.data || cityWeatherRes;
    weatherAlerts = alertsRes.data || alertsRes;
  } catch (err) {
    console.warn(`[news-service] Weather service call failed: ${err.message}`);
    weatherError = {
      message: err.message,
      targetUrl: `${WEATHER_SERVICE_URL}/api/weather/${encodeURIComponent(city)}`,
    };
  }

  const latencyMs = Date.now() - startTime;

  res.json({
    success: true,
    service: "news-service",
    interServiceCommunication: {
      targetService: "weather-service",
      targetUrl: WEATHER_SERVICE_URL,
      status: weatherError ? "degraded" : "connected",
      latencyMs,
      error: weatherError,
    },
    weatherSummary: weatherData
      ? {
          city: weatherData.city,
          country: weatherData.country,
          temperatureC: weatherData.temperatureC,
          temperatureF: weatherData.temperatureF,
          condition: weatherData.condition,
          forecast: weatherData.forecast,
        }
      : null,
    activeAlerts: weatherAlerts || [],
    totalArticles: articles.length,
    articles,
  });
});

/**
 * GET /api/news/:id/with-weather
 * Returns a specific article enriched with weather for a requested city.
 */
router.get("/:id/with-weather", async (req, res) => {
  const article = news.find((n) => n.id === req.params.id);

  if (!article) {
    return res.status(404).json({
      success: false,
      message: `Article with id '${req.params.id}' not found`,
    });
  }

  const city = req.query.city || "New York";
  const startTime = Date.now();
  let weatherData = null;
  let weatherError = null;

  try {
    const weatherRes = await fetchFromWeatherService(
      `/api/weather/${encodeURIComponent(city)}`
    );
    weatherData = weatherRes.data || weatherRes;
  } catch (err) {
    weatherError = err.message;
  }

  res.json({
    success: true,
    article,
    localWeather: weatherData,
    interService: {
      connected: !weatherError,
      targetUrl: WEATHER_SERVICE_URL,
      latencyMs: Date.now() - startTime,
      error: weatherError,
    },
  });
});

/**
 * GET /api/news/:id
 * Returns a single news article by ID.
 */
router.get("/:id", (req, res) => {
  const article = news.find((n) => n.id === req.params.id);

  if (!article) {
    return res.status(404).json({
      success: false,
      message: `Article with id '${req.params.id}' not found`,
    });
  }

  res.json({ success: true, data: article });
});

module.exports = router;
