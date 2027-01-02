#!/usr/bin/env bash
# ทดสอบ lab ทั้งชุด ต้องเปิด ./up.sh ก่อน
# shellcheck disable=SC2016
#   ./test.sh signals        metric, log, trace และลิงก์ระหว่างกัน
#   ./test.sh detect         ทำให้พังแล้วข้อความต้องถึงเวร
#   ./test.sh faults 1 2 3   โจทย์ตามเลขที่ระบุ ต้องเห็นอาการ และหายหลัง reset
set -euo pipefail
cd "$(dirname "$0")"
. ./lib.sh

ge() { [ -n "$1" ] && awk -v a="$1" -v b="$2" 'BEGIN { exit !(a >= b) }'; }
lt() { [ -n "$1" ] && awk -v a="$1" -v b="$2" 'BEGIN { exit !(a < b) }'; }
p95() { value "histogram_quantile(0.95, sum by (le)(rate(http_request_duration_seconds_bucket{$1}[30s])))"; }
user_bad() { value 'sum(rate(user_requests_total{result="bad"}[30s])) / sum(rate(user_requests_total[30s]))'; }
server_bad() { value 'sum(rate(http_requests_total{service="links",code=~"5.."}[30s])) / sum(rate(http_requests_total{service="links"}[30s])) or vector(0)'; }
errors() { logs "{service_name=~\"links|checker\"} | json | level=\"error\" | msg!=\"request\" | $1" 1; }

signals() {
  # ส่ง request หนึ่งครั้ง แล้วตามหาให้เจอครบทั้งสามทาง
  curl -fs -XPOST localhost:8080/links -A "test-$$" -H 'Content-Type: application/json' -d '{"url":"https://test.example/"}' > /dev/null
  wait_for "log ของ request นี้" 20 "[ -n \"\$(logs '{service_name=\"links\"} |= \"test-$$\"' 1)\" ]"
  id=$(logs "{service_name=\"links\"} |= \"test-$$\"" 1 | jq -r .trace_id)
  wait_for "trace จากเลขใน log ข้ามสอง service" 30 "trace $id | grep 'lookup blocklist'"
  trace "$id"
  wait_for "log ของทั้งสอง service จาก trace_id เดียว" 20 "[ \$(logs '{service_name=~\"links|checker\"} | trace_id=\"$id\"' | wc -l) -ge 2 ]"
  wait_for "exemplar" 30 '[ "$(curl -s "localhost:9090/api/v1/query_exemplars" --data-urlencode "query=http_request_duration_seconds_bucket" --data-urlencode "start=$(($(date +%s) - 300))" --data-urlencode "end=$(date +%s)" | jq ".data | length")" -gt 0 ]'
  wait_for "dashboard" 10 'curl -fs localhost:3000/api/dashboards/uid/links'
  [ "$(q 'up == 0' | wc -l)" = 0 ] && echo "✓ ดึง metric ได้ครบทุกเป้า"
}

symptom() {
  case $1 in
    1) ge "$(p95 'service="checker"')" 1 && ge "$(p95 'service="links",path="/links"')" 1 ;;
    2) [ -n "$(errors 'host="shop.example" | reason="HTTPError"')" ] && ge "$(server_bad)" 0.01 ;;
    3) errors 'reason=~".*OutOfMemory.*"' | grep maxmemory && ge "$(server_bad)" 0.05 ;;
    4) logq 'topk(1, sum by (client)(count_over_time({service_name="links"} | json | msg="request" [30s])))' | grep price-bot && ge "$(value 'sum(rate(http_requests_total{service="links"}[30s]))')" 60 ;;
    5) ge "$(p95 'service="links",path="/recent"')" 0.4 && lt "$(p95 'service="checker"')" 0.1 ;;
    6) logs '{service_name="links"} |= "SIGKILL"' 1 | grep "out of memory" ;;
    7) ge "$(user_bad)" 0.5 && ge "$(value 'max_over_time(http_requests_in_progress{service="links"}[2m])')" 8 && lt "$(value 'max_over_time(rate(process_cpu_seconds_total{service="links"}[30s])[2m:5s])')" 0.5 ;;
    8) [ "$(curl -s 'localhost:9093/api/v2/alerts?active=false&silenced=true' | jq '[.[] | select(.labels.alertname == "LinksErrorBudgetFast")] | length')" -ge 1 ] ;;
    9) [ "$(value 'up{service="links"}')" = 0 ] && lt "$(user_bad)" 0.01 ;;
    10) ge "$(user_bad)" 0.1 && lt "$(server_bad)" 0.001 ;;
  esac
}

healthy() { lt "$(user_bad)" 0.001 && lt "$(server_bad)" 0.001 && lt "$(p95 'service="links"')" 0.1 && [ "$(value 'up{service="links"}')" = 1 ]; }

faults() {
  for n in "$@"; do
    curl -fs -XDELETE localhost:8090/
    ./fault.sh "$n" > /dev/null
    wait_for "ข้อ $n เห็นอาการ" 120 "symptom $n"
    ./fault.sh reset > /dev/null
    wait_for "ข้อ $n หายหลังแก้" 120 healthy
  done
}

detect() {
  # จาก error ครั้งแรกจนข้อความถึงเวร
  ./fault.sh fresh
  sleep 45
  ./fault.sh 2
  wait_for "ข้อความถึงเวร" 90 "pager | grep '\[page\] FIRING.*LinksErrorBudgetFast'"
  ./fault.sh reset > /dev/null
}

suite=$1; shift
"$suite" "$@"
