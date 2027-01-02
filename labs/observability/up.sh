#!/usr/bin/env bash
# เปิด lab ทั้งชุด รอจนมีข้อมูลเข้าครบทั้ง metric, log และ trace
# shellcheck disable=SC2016
set -euo pipefail
cd "$(dirname "$0")"
. ./lib.sh
docker compose up -d --build --quiet-pull
wait_for "แอปตอบ" 60 'curl -fs localhost:8080/healthz'
wait_for "metric" 60 '[ -n "$(value "sum(rate(http_requests_total{service=\"links\"}[1m])) > 0")" ]'
wait_for "log" 60 '[ "$(logs "{service_name=\"links\"}" 1 | wc -l)" -gt 0 ]'
wait_for "trace" 90 '[ -n "$(traces "{}" 1)" ]'
wait_for "Grafana" 90 'curl -fs localhost:3000/api/health'
cat <<'TXT'

Grafana        http://localhost:3000/d/links
Prometheus     http://localhost:9090
Alertmanager   http://localhost:9093
ข้อความถึงเวร     http://localhost:8090
TXT
