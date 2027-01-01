#!/usr/bin/env bash
# ฟังก์ชันเรียก Jenkins API ใช้ร่วมกันใน run-job.sh และ experiment.sh
base=http://127.0.0.1:8081
jar="$(mktemp)"
trap 'rm -f "$jar"' EXIT
# ส่งรหัสผ่านทาง stdin เพื่อไม่ให้เห็นใน ps
api() { curl --fail --silent --show-error --cookie "$jar" --cookie-jar "$jar" --config - "$@" \
  <<< "user = \"admin:$(< secrets/admin_password)\""; }
field() { python3 -c 'import json,sys; print(json.load(sys.stdin).get(sys.argv[1]))' "$1"; }
post() { api --request POST --header "Jenkins-Crumb: $(api "$base/crumbIssuer/api/json" | field crumb)" "$@"; }
