#!/usr/bin/env bash
# สร้างรหัสผ่าน, SSH key และ .env ครั้งแรก  ใช้: ./setup.sh
set -euo pipefail
cd "$(dirname "$0")"

command -v ssh-keygen > /dev/null || { echo "ต้องติดตั้ง OpenSSH client ก่อน (คำสั่ง ssh-keygen)" >&2; exit 1; }
mkdir -p secrets
chmod 700 secrets
[[ -s secrets/admin_password ]] || head -c 18 /dev/urandom | base64 | tr -d '\n' > secrets/admin_password
[[ -s secrets/agent_key ]] || ssh-keygen -q -t ed25519 -N "" -C jenkins-agent -f secrets/agent_key
# container อ่านในชื่อ uid 1000 จึงต้องอ่านได้ ส่วนโฟลเดอร์ 700 กันผู้ใช้อื่นบนเครื่องไว้แล้ว
chmod 644 secrets/admin_password secrets/agent_key

cat > .env <<ENV
REPO_URL=${REPO_URL:-$(git remote get-url origin)}
REPO_BRANCH=${REPO_BRANCH:-$(git rev-parse --abbrev-ref HEAD)}
AGENT_PUBKEY=$(cat secrets/agent_key.pub)
ENV
echo "พร้อมแล้ว รัน: docker compose up --build --detach --wait"
echo "เข้า http://localhost:8081 ชื่อ admin รหัสผ่านอยู่ใน labs/jenkins/secrets/admin_password"
