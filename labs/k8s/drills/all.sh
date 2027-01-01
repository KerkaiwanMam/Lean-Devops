#!/usr/bin/env bash
# ตรวจชุดโจทย์เอง: ทุกข้อต้องพังก่อนแก้ และผ่านหลังใช้เฉลย
set -uo pipefail
cd "$(dirname "$0")" || exit

one() {
  ./drill.sh start "$1" > /dev/null
  sleep 5
  if WAIT=5s ./drill.sh check "$1" > /dev/null 2>&1; then echo "ข้อ $1: ตัวที่พังกลับผ่าน"; return 1; fi
  ./drill.sh solve "$1" > /dev/null
  ./drill.sh check "$1" 2>&1 | tail -1
  [[ "${PIPESTATUS[0]}" == 0 ]]
}

pids=()
for n in {1..12}; do one "$n" & pids+=($!); done
bad=0
for p in "${pids[@]}"; do wait "$p" || bad=1; done
exit "$bad"
