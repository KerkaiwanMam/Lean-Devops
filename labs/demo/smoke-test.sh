#!/usr/bin/env bash
# ใช้: ./smoke-test.sh [base-url]   ตรวจว่าระบบที่รันอยู่ใช้งานได้จริง
set -euo pipefail

base="${1:-http://127.0.0.1:8080}"

curl --fail --silent --show-error "$base/healthz" > /dev/null
echo "ok: healthz"

id="$(curl --fail --silent --show-error --json '{"url":"https://example.com/"}' "$base/links" \
  | sed -E 's/.*"id":"([^"]+)".*/\1/')"
echo "ok: สร้างลิงก์"

target="$(curl --fail --silent --show-error --output /dev/null --write-out '%{redirect_url}' "$base/links/$id")"
if [[ "$target" != "https://example.com/" ]]; then
  echo "FAIL: ลิงก์ชี้ไป '$target'" >&2
  exit 1
fi
echo "ok: เปิดลิงก์"
