#!/usr/bin/env bash
###############################################################################
# Load Generator Script for docker-k8s Platform
#
# Simulates realistic user behavior across news-service and weather-service,
# including cross-service communication (news-service -> weather-service).
#
# Usage:
#   ./scripts/generate-load.sh [options]
#
# Options:
#   -u, --news-url <url>      news-service URL (default: http://localhost:3000)
#   -w, --weather-url <url>   weather-service URL (default: http://localhost:3001)
#   -r, --rate <seconds>      delay between requests in seconds (default: 0.5)
#   -c, --count <number>      number of requests to run (default: 0 = infinite)
#   -h, --help                show this help message
###############################################################################

set -euo pipefail

# ── Color codes ──────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# ── Defaults ─────────────────────────────────────────────────────────────────
NEWS_URL="http://localhost:3000"
WEATHER_URL="http://localhost:3001"
DELAY=0.5
MAX_REQUESTS=0
CITIES=("New%20York" "London" "Tokyo" "Sydney" "Mumbai" "Paris" "Berlin")
CATEGORIES=("Technology" "DevOps" "AI" "Cloud")
TOTAL=0
SUCCESS=0
FAILED=0
START_TIME=$(date +%s)

# ── Parse Arguments ──────────────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
  case "$1" in
    -u|--news-url)
      NEWS_URL="$2"
      shift 2
      ;;
    -w|--weather-url)
      WEATHER_URL="$2"
      shift 2
      ;;
    -r|--rate)
      DELAY="$2"
      shift 2
      ;;
    -c|--count)
      MAX_REQUESTS="$2"
      shift 2
      ;;
    -h|--help)
      echo -e "${BOLD}Load Generator for docker-k8s microservices${NC}"
      echo "Simulates real user browsing patterns, exercising inter-service communication."
      echo ""
      echo "Options:"
      echo "  -u, --news-url <url>      Base URL for news-service (default: http://localhost:3000)"
      echo "  -w, --weather-url <url>   Base URL for weather-service (default: http://localhost:3001)"
      echo "  -r, --rate <seconds>      Delay between requests (default: 0.5s = ~2 req/s)"
      echo "  -c, --count <number>      Total requests (default: 0 = infinite until Ctrl+C)"
      echo "  -h, --help                Show this help message"
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

# ── Print Summary on Exit ────────────────────────────────────────────────────
cleanup() {
  echo ""
  echo -e "${BOLD}═══════════════════════════════════════════════════════════${NC}"
  echo -e "${BOLD}               Load Generation Summary                    ${NC}"
  echo -e "${BOLD}═══════════════════════════════════════════════════════════${NC}"
  END_TIME=$(date +%s)
  ELAPSED=$((END_TIME - START_TIME))
  [[ $ELAPSED -eq 0 ]] && ELAPSED=1
  RPS=$(echo "scale=2; $TOTAL / $ELAPSED" | bc 2>/dev/null || echo "N/A")

  echo -e "  Total Requests  : ${CYAN}${TOTAL}${NC}"
  echo -e "  Successful (2xx): ${GREEN}${SUCCESS}${NC}"
  echo -e "  Failed          : ${RED}${FAILED}${NC}"
  echo -e "  Elapsed Time    : ${ELAPSED}s"
  echo -e "  Avg Throughput  : ${RPS} req/s"
  echo -e "${BOLD}═══════════════════════════════════════════════════════════${NC}"
  exit 0
}
trap cleanup SIGINT SIGTERM

echo -e "${BOLD}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║      Starting Microservices Load Generator               ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════════╝${NC}"
echo -e "  News Service    : ${BLUE}${NEWS_URL}${NC}"
echo -e "  Weather Service : ${BLUE}${WEATHER_URL}${NC}"
echo -e "  Request Delay   : ${YELLOW}${DELAY}s${NC}"
echo -e "  Target Requests : $([[ $MAX_REQUESTS -eq 0 ]] && echo "Infinite (press Ctrl+C to stop)" || echo "$MAX_REQUESTS")"
echo ""

# ── Main Loop ────────────────────────────────────────────────────────────────
while true; do
  if [[ $MAX_REQUESTS -gt 0 ]] && [[ $TOTAL -ge $MAX_REQUESTS ]]; then
    cleanup
  fi

  TOTAL=$((TOTAL + 1))
  TIMESTAMP=$(date +"%Y-%m-%d %H:%M:%S")

  # Weighted endpoint selection (simulating real user distribution)
  ROLL=$((RANDOM % 100))
  RAND_CITY=${CITIES[$((RANDOM % ${#CITIES[@]}))]}
  RAND_CAT=${CATEGORIES[$((RANDOM % ${#CATEGORIES[@]}))]}
  RAND_ID=$(( (RANDOM % 4) + 1 ))

  if [[ $ROLL -lt 40 ]]; then
    # 40%: News with Weather (EXERCISES NEWS -> WEATHER INTER-SERVICE CALL)
    ENDPOINT="${NEWS_URL}/api/news/with-weather?city=${RAND_CITY}"
    DESC="[INTER-SVC] news/with-weather (${RAND_CITY})"
  elif [[ $ROLL -lt 60 ]]; then
    # 20%: Weather with News (EXERCISES WEATHER -> NEWS INTER-SERVICE CALL)
    ENDPOINT="${WEATHER_URL}/api/weather/${RAND_CITY}/with-news"
    DESC="[INTER-SVC] weather/with-news (${RAND_CITY})"
  elif [[ $ROLL -lt 75 ]]; then
    # 15%: News feed with category
    ENDPOINT="${NEWS_URL}/api/news?category=${RAND_CAT}"
    DESC="[NEWS] /api/news?category=${RAND_CAT}"
  elif [[ $ROLL -lt 85 ]]; then
    # 10%: Specific news article
    ENDPOINT="${NEWS_URL}/api/news/${RAND_ID}"
    DESC="[NEWS] /api/news/${RAND_ID}"
  elif [[ $ROLL -lt 95 ]]; then
    # 10%: Weather alerts
    ENDPOINT="${WEATHER_URL}/api/weather/alerts/current"
    DESC="[WEATHER] /api/weather/alerts/current"
  else
    # 5%: Diagnostic health check
    ENDPOINT="${NEWS_URL}/api/news/internal/weather-health"
    DESC="[HEALTH] news -> weather ping"
  fi

  # Execute request with timing
  CURL_OUT=$(curl -s -o /dev/null -w "%{http_code} %{time_total}" --max-time 5 "$ENDPOINT" 2>/dev/null || echo "000 0.000")
  HTTP_CODE=$(echo "$CURL_OUT" | awk '{print $1}')
  TIME_TOTAL=$(echo "$CURL_OUT" | awk '{print $2}')
  LATENCY_MS=$(echo "$TIME_TOTAL * 1000 / 1" | bc 2>/dev/null || echo "0")

  if [[ "$HTTP_CODE" =~ ^2 ]]; then
    SUCCESS=$((SUCCESS + 1))
    COLOR=$GREEN
  elif [[ "$HTTP_CODE" =~ ^[45] ]]; then
    FAILED=$((FAILED + 1))
    COLOR=$RED
  else
    FAILED=$((FAILED + 1))
    COLOR=$YELLOW
  fi

  printf "[%s] #%-5d %-42s Status: ${COLOR}%-3s${NC} (%4sms)\n" \
    "$TIMESTAMP" "$TOTAL" "$DESC" "$HTTP_CODE" "$LATENCY_MS"

  sleep "$DELAY"
done
