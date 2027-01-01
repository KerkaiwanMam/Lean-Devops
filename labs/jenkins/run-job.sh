#!/usr/bin/env bash
# สั่งรัน job ผ่าน API รอจนจบ แล้วแสดง log
# ใช้: ./run-job.sh [ชื่อ job] [id ของ input ที่ให้กดอนุมัติแทน]
set -euo pipefail
cd "$(dirname "$0")"
source ./lib.sh

job="${1:-demo}"
approve="${2:-}"
number="$(api "$base/job/$job/api/json" | field nextBuildNumber)"
post "$base/job/$job/build"
echo "สั่งรัน $job #$number"

result=None
for _ in $(seq 200); do
  sleep 3
  if [[ -n "$approve" ]]; then
    post "$base/job/$job/$number/input/$approve/proceedEmpty" > /dev/null 2>&1 || true
  fi
  result="$(api "$base/job/$job/$number/api/json" 2> /dev/null | field result 2> /dev/null || echo None)"
  [[ "$result" == None ]] || break
done
api "$base/job/$job/$number/consoleText" || true
echo "ผล: $result"
[[ "$result" == SUCCESS ]]
