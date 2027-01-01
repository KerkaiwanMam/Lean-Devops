#!/usr/bin/env bash
# ยิง demo จากข้างใน cluster  ใช้: ./load.sh [วินาที] [url]
set -euo pipefail
cd "$(dirname "$0")"
# namespace ที่บังคับระดับ restricted รับเฉพาะ Pod ที่ประกาศข้อจำกัดครบ (ตอน 8.8)
name="load-$RANDOM"
safe='{"spec":{"securityContext":{"runAsNonRoot":true,"seccompProfile":{"type":"RuntimeDefault"}},
  "containers":[{"name":"'$name'","securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]}}}]}}'

kubectl run "$name" --image=demo:1 --restart=Never --rm --stdin --quiet \
  --override-type=strategic --overrides="$safe" \
  --env="SECONDS_TO_RUN=${1:-20}" --env="URL=${2:-http://demo/version}" \
  --command -- /venv/bin/python - < load.py
