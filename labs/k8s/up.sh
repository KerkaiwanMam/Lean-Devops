#!/usr/bin/env bash
# เปิด cluster ฝึก แล้วนำ image ของแอป demo เข้าไป 2 เวอร์ชัน
# ใช้: ./up.sh   (เปลี่ยนไฟล์ตั้งค่าได้ด้วย KIND_CONFIG)
set -euo pipefail
cd "$(dirname "$0")"

if [[ " $(kind get clusters 2> /dev/null | tr '\n' ' ') " != *" lab "* ]]; then
  kind create cluster --name lab --config "${KIND_CONFIG:-kind.yaml}" --wait 120s
fi

for v in 1 2; do
  docker build --quiet --build-arg APP_VERSION="$v" --tag "demo:$v" ../demo
done
kind load docker-image demo:1 demo:2 --name lab

kubectl get nodes
