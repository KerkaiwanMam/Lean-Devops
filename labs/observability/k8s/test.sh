#!/usr/bin/env bash
# ตรวจตอน 10.9 ต้องเปิด ./up.sh ก่อน
# shellcheck disable=SC2016
set -euo pipefail
cd "$(dirname "$0")"
. ../lib.sh
prom() { kubectl get --raw "/api/v1/namespaces/monitoring/services/mon-kube-prometheus-stack-prometheus:9090/proxy/api/v1/$1"; }
count() { prom "query?query=$(jq -rn --arg q "$1" '$q|@uri')" | jq '.data.result | length'; }

wait_for "ServiceMonitor ดึงครบ 3 Pod" 180 '[ "$(count "up{namespace=\"shop\"} == 1")" -ge 3 ]'
wait_for "metric ของแอป" 60 '[ "$(count "sum(rate(http_requests_total{namespace=\"shop\",service=\"links\"}[1m])) > 0")" = 1 ]'
wait_for "metric ของ Kubernetes" 120 '[ "$(count "kube_deployment_status_replicas_available{namespace=\"shop\"}")" -ge 5 ]'
wait_for "metric ของ container" 120 '[ "$(count "container_memory_working_set_bytes{namespace=\"shop\",container=\"links\"}")" -ge 2 ]'
wait_for "กฎ alert ของเรา" 60 'prom rules | grep LinksErrors'

kubectl -n shop set env deployment/checker FAULT=f2 > /dev/null
wait_for "alert ถึงเวร" 240 'kubectl -n shop logs deployment/pager | grep "FIRING.*LinksErrors"'
kubectl -n shop logs deployment/pager | tail -3
kubectl -n shop set env deployment/checker FAULT- > /dev/null
wait_for "แจ้งว่าหายแล้ว" 480 'kubectl -n shop logs deployment/pager | grep "RESOLVED.*LinksErrors"'
echo "alert ที่ดังอยู่ตอนปกติ:"
prom alerts | jq -r '.data.alerts[] | [.state, .labels.alertname, .labels.severity // "-"] | @tsv' | sort | uniq -c
