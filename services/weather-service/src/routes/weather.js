const express = require("express");
const router = express.Router();
const { weatherReports, alerts } = require("../data/mockWeather");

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
