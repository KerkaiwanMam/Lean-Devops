#!/usr/bin/env bash
# โจทย์ไล่ปัญหาของตอน 10.11
#   ./fault.sh 3        ทำให้พังแบบที่ 3
#   ./fault.sh random   สุ่ม ไม่บอกว่าแบบไหน
#   ./fault.sh reveal   บอกว่าที่สุ่มไว้คือข้อไหน
#   ./fault.sh reset    กลับเป็นปกติ
#   ./fault.sh fresh    reset และลบประวัติ metric ให้ alert เริ่มจากศูนย์
set -euo pipefail
cd "$(dirname "$0")"
STATE=.fault

up() { docker compose up -d --no-build "$@" > /dev/null 2>&1; }
redis() { docker compose exec -T redis redis-cli "$@" > /dev/null; }
silence() { docker compose exec -T alertmanager amtool --alertmanager.url=http://localhost:9093 silence "$@"; }

reset() {
  redis config set maxmemory 0
  # shellcheck disable=SC2086
  ids=$(silence query -q) && [ -z "$ids" ] || silence expire $ids
  up links checker users
  rm -f "$STATE"
}

start() {
  case $1 in
    1) CHECKER_VERSION=2 CHECKER_FAULT=f1 up checker ;;
    2) CHECKER_VERSION=2 CHECKER_FAULT=f2 up checker ;;
    3) redis config set maxmemory 1mb ;;
    4) EXTRA_RPS=${BOT_RPS:-400} up users ;;
    5) LINKS_VERSION=2 LINKS_FAULT=f5 up links ;;
    6) LINKS_VERSION=2 LINKS_FAULT=f6 up links ;;
    7) LINKS_VERSION=2 LINKS_FAULT=f7 up links ;;
    8)
      silence add --author=somchai --comment="ปรับปรุงระบบ เดี๋ยวมาปิด" --duration=30d service=links > /dev/null
      CHECKER_VERSION=2 CHECKER_FAULT=f2 up checker
      ;;
    9) LINKS_VERSION=2 LINKS_FAULT=f9 up links ;;
    10)
      LINKS_VERSION=2 LINKS_FAULT=f10 up links
      redis config set maxmemory 1mb
      ;;
    *) echo "ไม่มีข้อ $1 (มี 1–10)" >&2; exit 1 ;;
  esac
  echo "$1" > "$STATE"
}

fresh() {
  reset
  docker compose rm -sf prometheus alertmanager > /dev/null 2>&1
  docker volume rm -f obs_prometheus > /dev/null
  up
  curl -fs --retry 20 --retry-delay 1 --retry-all-errors -o /dev/null localhost:9090/-/ready
  curl -fs -XDELETE localhost:8090/
}

case ${1:-} in
  fresh) fresh && echo "เริ่มใหม่แล้ว รอ 1 นาทีให้มีข้อมูลก่อนทำให้พัง" ;;
  reset) reset && echo "กลับเป็นปกติแล้ว รอราว 1 นาทีให้กราฟนิ่ง" ;;
  reveal) echo "ข้อ $(cat "$STATE")" ;;
  random) reset && start $((RANDOM % 10 + 1)) && echo "เริ่มพังเมื่อ $(date +%H:%M:%S) เปิด dashboard แล้วจับเวลา" ;;
  [0-9]*) reset && start "$1" && echo "เริ่มพังเมื่อ $(date +%H:%M:%S)" ;;
  *) sed -n '2,8p' "$0" ;;
esac
