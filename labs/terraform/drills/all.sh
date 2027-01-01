#!/usr/bin/env bash
# ยืนยันว่าทุกข้อพังก่อนแก้ และผ่านหลังแก้
set -euo pipefail
cd "$(dirname "$0")"

one() {
  ./drill.sh start "$1" > /dev/null
  if ./drill.sh check "$1" > "work/$1.before" 2>&1; then echo "ข้อ $1: ต้องไม่ผ่านก่อนแก้"; return 1; fi
  ./drill.sh solve "$1" > /dev/null
  ./drill.sh check "$1"
  ./drill.sh clean "$1"
  rm -f "work/$1.before"
}

pids=()
for n in $(seq 10); do one "$n" & pids+=($!); done
status=0
for pid in "${pids[@]}"; do wait "$pid" || status=1; done
exit $status
