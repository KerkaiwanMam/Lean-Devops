#!/usr/bin/env bash
# ทำเครื่องล่มระหว่างมีคนใช้ แล้วนับ request ที่เสีย
#   ./experiment.sh up
#   ./experiment.sh 1   เครื่องดับ ไม่มี health check
#   ./experiment.sh 2   เครื่องดับ มี health check
#   ./experiment.sh 3   ดึงออกก่อน แล้วค่อยปิด
#   ./experiment.sh 4   เปลี่ยนเวอร์ชันทีละเครื่อง
#   ./experiment.sh 5   ข้อมูลอยู่ในเครื่อง เทียบกับอยู่ที่กลาง
#   ./experiment.sh down
cd "$(dirname "$0")" || exit 1
set -euo pipefail

url=http://127.0.0.1:8090
lb() { docker compose exec -T lb sh -c "echo '$1' | nc 127.0.0.1 9999"; }
probe() { python3 probe.py "$url/version" --rate 20 "$@"; }
say() { echo; echo "▶ $*"; }

ready() { # รอให้ตัวกระจายโหลดเห็นเครื่องพร้อมครบ
  for _ in $(seq 60); do
    [[ "$(lb "show stat" | grep --count --extended-regexp '^app,app[123],.*,UP,' || true)" != 3 ]] || return 0
    sleep 0.5
  done
  echo "เครื่องไม่พร้อมครบ 3 ตัว ดู: docker compose logs" >&2; return 1
}
start() {
  docker compose up --detach --quiet-pull lb app1 app2 app3 > /dev/null 2>&1 || { docker compose up --detach lb app1 app2 app3; return 1; }
  for n in 1 2 3; do lb "enable health app/app$n" > /dev/null; lb "set server app/app$n state ready" > /dev/null; done
  ready
}
drain() { # หยุดส่งงานใหม่ รองานเก่าจบ
  lb "set server app/$1 state drain" > /dev/null; sleep 2
}

case "${1:-}" in
  up) start; echo "พร้อม: $url/version" ;;
  1)
    start
    lb "disable health app/app1" > /dev/null
    say "app1 ดับในวินาทีที่ 5 และไม่มีใครตรวจ"
    (sleep 5; docker compose kill app1 > /dev/null 2>&1) &
    probe --seconds 20 --min-failed 50
    ;;
  2)
    start
    say "app1 ดับในวินาทีที่ 5 มีการตรวจทุก 2 วินาที พลาด 2 ครั้งเลิกส่ง"
    (sleep 5; docker compose kill app1 > /dev/null 2>&1) &
    # ช้าสุดราว 8 วินาที: ปิดเครื่อง 1 + (รอรอบตรวจ 2 + timeout 1) x 2 รอบ แล้วต้องไม่เสียอีก
    probe --seconds 20 --min-failed 1 --max-failed 70 --clean-tail 6
    ;;
  3)
    start
    say "ดึง app1 ออกในวินาทีที่ 5 รอ 2 วินาที แล้วปิด"
    (sleep 5; drain app1; docker compose stop app1 > /dev/null 2>&1) &
    probe --seconds 15 --max-failed 0
    ;;
  4)
    start
    say "เปลี่ยนจาก v1 เป็น v2 ทีละเครื่อง"
    (
      sleep 2
      for app in app1 app2 app3; do
        drain "$app"
        APP_VERSION=v2 docker compose up --detach --no-deps "$app" > /dev/null 2>&1
        sleep 1
        lb "set server app/$app state ready" > /dev/null
        ready
      done
    ) &
    probe --seconds 45 --max-failed 0
    wait
    for _ in 1 2 3; do curl --silent "$url/version"; done
    ;;
  5)
    try() {
      local id found=0
      id="$(curl --silent --fail --json '{"url":"https://example.com/"}' "$url/links" | sed -E 's/.*"id":"([^"]+)".*/\1/')"
      for _ in $(seq 9); do
        [[ "$(curl --silent --output /dev/null --write-out '%{http_code}' "$url/links/$id")" != 302 ]] || found=$(( found + 1 ))
      done
      echo "สร้างลิงก์ 1 อัน เปิด 9 ครั้ง เจอ $found ครั้ง"
      [[ "$found" == "$1" ]]
    }
    start
    say "แต่ละเครื่องเก็บข้อมูลเอง"
    try 3
    say "ทุกเครื่องใช้ Redis ตัวเดียวกัน"
    export REDIS_URL=redis://redis:6379/0
    docker compose up --detach --quiet-pull redis > /dev/null 2>&1
    start
    try 9
    unset REDIS_URL
    start
    ;;
  down) docker compose down ;;
  *) sed -n '2,10s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
