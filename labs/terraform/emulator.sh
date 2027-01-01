#!/usr/bin/env bash
# AWS จำลอง (moto) ใน Docker  ใช้: ./emulator.sh start | stop
# ข้อมูลอยู่ใน memory หยุดแล้วหายหมด
set -euo pipefail
port="${EMULATOR_PORT:-5000}" # Mac ใช้ 5000 กับ AirPlay ถ้าชน: export EMULATOR_PORT=5001

case "${1:-}" in
  start)
    docker run --detach --rm --name tf-aws --publish "127.0.0.1:$port:5000" \
      --env MOTO_IAM_LOAD_MANAGED_POLICIES=true motoserver/moto:5.2.7 > /dev/null
    until curl --fail --silent --output /dev/null "http://127.0.0.1:$port/moto-api/"; do sleep 0.5; done
    echo "พร้อมแล้ว ต่อไป: source env.sh"
    ;;
  stop) docker stop tf-aws > /dev/null ;;
  *) sed -n '2,3p' "$0"; exit 2 ;;
esac
