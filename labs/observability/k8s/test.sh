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

show() { echo "--- $1"; prom "query?query=$(jq -rn --arg q "$1" '$q|@uri')" | jq -r '.data.result[] | [(.metric | del(.__name__) | to_entries | map("\(.key)=\(.value)") | join(" ")), .value[1]] | @tsv'; }
kubectl -n monitoring get pods -o custom-columns=NAME:.metadata.name,NODE:.spec.nodeName
echo "ServiceMonitor ที่แถมมา: $(kubectl -n monitoring get servicemonitors -o name | wc -l)"
echo "กฎ alert ที่แถมมา: $(prom 'rules?type=alert' | jq '[.data.groups[].rules[]] | length')"
echo "dashboard ที่แถมมา: $(kubectl -n monitoring get configmaps -l grafana_dashboard=1 -o name | wc -l)"
show 'sum by (pod)(container_memory_working_set_bytes{namespace="shop",container!=""}) / sum by (pod)(kube_pod_container_resource_limits{namespace="shop",resource="memory"})'
show 'sum by (pod)(rate(http_requests_total{namespace="shop",service="links"}[1m]))'
show 'kube_deployment_status_replicas_available{namespace="shop",deployment="links"}'
show 'prometheus_tsdb_head_series'
show 'sum(container_memory_working_set_bytes{namespace="monitoring",container!=""}) / 1024 / 1024'

# กับดัก: ServiceMonitor ที่อ้างชื่อ port ผิด ไม่มี error ที่ไหนเลย มีแต่ความเงียบ
kubectl -n shop patch servicemonitor shop --type json -p '[{"op":"replace","path":"/spec/endpoints/0/port","value":"web"}]'
wait_for "ชื่อ port ผิด เป้าหายไปเงียบ ๆ" 120 '[ "$(count "up{namespace=\"shop\"}")" = 0 ]'
kubectl -n shop describe servicemonitor shop | tail -4
kubectl apply -f monitor.yaml > /dev/null
wait_for "แก้แล้วกลับมาครบ" 120 '[ "$(count "up{namespace=\"shop\"} == 1")" -ge 3 ]'

kubectl -n shop set env deployment/checker FAULT=f2 > /dev/null
wait_for "alert ถึงเวร" 240 'kubectl -n shop logs deployment/pager | grep "FIRING.*LinksErrors"'
kubectl -n shop logs deployment/pager | tail -3
kubectl -n shop set env deployment/checker FAULT- > /dev/null
wait_for "แจ้งว่าหายแล้ว" 480 'kubectl -n shop logs deployment/pager | grep "RESOLVED.*LinksErrors"'
echo "alert ที่ดังอยู่ตอนปกติ:"
prom alerts | jq -r '.data.alerts[] | [.state, .labels.alertname, .labels.severity // "-"] | @tsv' | sort | uniq -c
