#!/usr/bin/env bash
# เปิด registry และ server จำลอง พร้อมสร้าง SSH key สำหรับ CI  ใช้: ./up.sh
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p keys
chmod 700 keys
[[ -s keys/deploy_key ]] || ssh-keygen -q -t ed25519 -N "" -C ci-deploy -f keys/deploy_key
echo "DEPLOY_PUBKEY=$(< keys/deploy_key.pub)" > .env
docker compose up --build --detach --wait

# อ่าน host key จากในตัว server โดยตรง ไม่ได้ถามผ่าน network จึงเชื่อได้
key="$(docker compose exec -T server cut -d' ' -f1,2 /etc/ssh/ssh_host_ed25519_key.pub)"
echo "[127.0.0.1]:2222 $key" > keys/known_hosts
echo "พร้อมแล้ว ลอง: ./release.sh v1"
