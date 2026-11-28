/**
 * Mock Weather Data
 * Simulates city weather reports, forecasts, and active weather alerts.
 */

const weatherReports = [
  {
    id: "nyc",
    city: "New York",
    country: "US",
    temperatureC: 18,
    temperatureF: 64,
    condition: "Partly Cloudy",
    humidity: 55,
    windSpeedKph: 14,
    uvIndex: 4,
    forecast: [
      { day: "Today", tempC: 18, condition: "Partly Cloudy" },
      { day: "Tomorrow", tempC: 21, condition: "Sunny" },
      { day: "Day After", tempC: 16, condition: "Rain" }
    ]
  },
  {
    id: "lon",
    city: "London",
    country: "UK",
    temperatureC: 13,
    temperatureF: 55,
    condition: "Light Rain",
    humidity: 78,
    windSpeedKph: 19,
    uvIndex: 2,
    forecast: [
      { day: "Today", tempC: 13, condition: "Light Rain" },
      { day: "Tomorrow", tempC: 14, condition: "Overcast" },
      { day: "Day After", tempC: 15, condition: "Clear" }
    ]
  },
  {
    id: "tyo",
    city: "Tokyo",
    country: "JP",
    temperatureC: 22,
    temperatureF: 72,
    condition: "Clear",
    humidity: 45,
    windSpeedKph: 8,
    uvIndex: 6,
    forecast: [
      { day: "Today", tempC: 22, condition: "Clear" },
      { day: "Tomorrow", tempC: 24, condition: "Sunny" },
      { day: "Day After", tempC: 20, condition: "Cloudy" }
    ]
  },
  {
    id: "mum",
    city: "Mumbai",
    country: "IN",
    temperatureC: 31,
    temperatureF: 88,
    condition: "Sunny",
    humidity: 65,
    windSpeedKph: 12,
    uvIndex: 9,
    forecast: [
      { day: "Today", tempC: 31, condition: "Sunny" },
      { day: "Tomorrow", tempC: 32, condition: "Hot" },
      { day: "Day After", tempC: 30, condition: "Sunny" }
    ]
  },
  {
    id: "syd",
    city: "Sydney",
    country: "AU",
    temperatureC: 25,
    temperatureF: 77,
    condition: "Breezy",
    humidity: 50,
    windSpeedKph: 22,
    uvIndex: 7,
    forecast: [
      { day: "Today", tempC: 25, condition: "Breezy" },
      { day: "Tomorrow", tempC: 23, condition: "Scattered Showers" },
      { day: "Day After", tempC: 26, condition: "Sunny" }
    ]
  }
];

const alerts = [
  {
    id: "alt-01",
    city: "London",
    severity: "Moderate",
    headline: "Coastal Gale Warning",
    expiresAt: "2026-11-29T18:00:00Z"
  }
];

module.exports = { weatherReports, alerts };
