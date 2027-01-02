#!/usr/bin/env bash
# ตรวจไฟล์ทั้งหมดโดยไม่ต้องเปิด lab: config, กฎ, unit test ของ alert และ dashboard
set -euo pipefail
cd "$(dirname "$0")"
run() { docker run --rm -v "$PWD:/w:ro" --workdir /w --entrypoint "$1" "${@:2}"; }

run promtool prom/prometheus:v3.17.0 check config prometheus/prometheus.yml
run promtool prom/prometheus:v3.17.0 test rules prometheus/tests/slo_test.yml
run amtool prom/alertmanager:v0.35.1 check-config alertmanager/alertmanager.yml
run /otelcol-contrib otel/opentelemetry-collector-contrib:0.167.0 validate --config=collector.yaml
run /otelcol-contrib otel/opentelemetry-collector-contrib:0.167.0 validate --config=collector.yaml --config=collector-sampling.yaml
run /usr/bin/loki grafana/loki:3.7.11 -config.file=loki.yaml -verify-config
docker compose config --quiet
python3 - <<'PY'
import json, pathlib, re
for path in pathlib.Path("grafana/dashboards").glob("*.json"):
    board = json.loads(path.read_text())
    print("dashboard", board["uid"], len(board["panels"]), "ช่อง")
# ทุก alert ต้องมี runbook ที่มีอยู่จริง
text = "".join(p.read_text() for p in pathlib.Path("prometheus/rules").glob("*.yml"))
for runbook in set(re.findall(r"runbook: labs/observability/(\S+)", text)):
    assert pathlib.Path(runbook).is_file(), runbook
assert text.count("alert: ") - 1 == text.count("runbook: "), "มี alert ที่ไม่มี runbook"
PY
echo "✓ ผ่านทั้งหมด"
