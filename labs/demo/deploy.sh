#!/usr/bin/env bash
# ใช้: ./deploy.sh <image> <tag>
# เปลี่ยนไปใช้เวอร์ชันใหม่ ถ้าไม่ healthy จะกลับไปเวอร์ชันเดิมเอง
set -euo pipefail

if (( $# != 2 )); then
  echo "ใช้: $0 <image> <tag>" >&2
  exit 2
fi
cd "$(dirname "$0")"

export IMAGE="$1" TAG="$2"
previous=""
if [[ -f .deployed ]]; then
  previous="$(< .deployed)"
fi

start() {
  docker compose up --detach --no-build --wait --wait-timeout 60
}

echo "กำลัง deploy ${IMAGE}:${TAG}"
docker compose pull --quiet app

if start; then
  echo "${IMAGE} ${TAG}" > .deployed
  echo "สำเร็จ: ${IMAGE}:${TAG}"
  exit 0
fi

echo "ล้มเหลว: ${IMAGE}:${TAG} ไม่ healthy" >&2
docker compose logs --tail 20 app >&2

if [[ -z "$previous" ]]; then
  echo "ไม่มีเวอร์ชันก่อนหน้าให้ย้อนกลับ" >&2
  exit 1
fi

read -r IMAGE TAG <<< "$previous"
echo "กำลังย้อนกลับไป ${IMAGE}:${TAG}" >&2
start
echo "ย้อนกลับสำเร็จ แต่ deploy ครั้งนี้ถือว่าล้มเหลว" >&2
exit 1
