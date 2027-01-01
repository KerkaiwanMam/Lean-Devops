#!/usr/bin/env bash
# สั่งรัน job ผ่าน API รอจนจบ แล้วแสดง log  ใช้: ./run-job.sh [ชื่อ job]
set -euo pipefail
cd "$(dirname "$0")"

job="${1:-demo}"
base=http://127.0.0.1:8081
jar="$(mktemp)"
trap 'rm -f "$jar"' EXIT
# ส่งรหัสผ่านทาง stdin เพื่อไม่ให้เห็นใน ps
api() { curl --fail --silent --show-error --cookie "$jar" --cookie-jar "$jar" --config - "$@" \
  <<< "user = \"admin:$(< secrets/admin_password)\""; }
field() { python3 -c 'import json,sys; print(json.load(sys.stdin).get(sys.argv[1]))' "$1"; }

number="$(api "$base/job/$job/api/json" | field nextBuildNumber)"
crumb="$(api "$base/crumbIssuer/api/json" | field crumb)"
api --request POST --header "Jenkins-Crumb: $crumb" "$base/job/$job/build"
echo "สั่งรัน $job #$number"

result=None
for _ in $(seq 120); do
  sleep 5
  result="$(api "$base/job/$job/$number/api/json" 2> /dev/null | field result 2> /dev/null || echo None)"
  [[ "$result" == None ]] || break
done
api "$base/job/$job/$number/consoleText" || true
echo "ผล: $result"
[[ "$result" == SUCCESS ]]
