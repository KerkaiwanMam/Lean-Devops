#!/usr/bin/env bash
# คำสั่งเดียวที่ key ของ CI เรียกได้ ตั้งไว้ใน authorized_keys
set -euo pipefail

read -r action tag extra <<< "${SSH_ORIGINAL_COMMAND:-}"
if [[ "$action" != deploy || -n "$extra" || ! "$tag" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$ ]]; then
  echo "ไม่อนุญาต: ใช้ได้เฉพาะ  deploy <tag>" >&2
  exit 2
fi
exec /opt/demo/deploy.sh "$(< /opt/demo/image)" "$tag"
