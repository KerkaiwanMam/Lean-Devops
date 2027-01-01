#!/usr/bin/env bash
# Git server ของ lab อยู่นอก cluster เพื่อให้ลบ cluster แล้ว Git ยังอยู่ (ตอน 9.10)
# ใช้: ./git-server.sh start | webhook | stop
set -euo pipefail
cd "$(dirname "$0")"
source env.sh

api() { # api METHOD path [json]
  curl --silent --show-error --fail-with-body --user "$GIT_USER:$GIT_PASSWORD" \
    --request "$1" --header 'Content-Type: application/json' ${3:+--data "$3"} "$GITEA/api/v1/$2"
}

case "${1:-}" in
  start)
    docker network inspect kind > /dev/null 2>&1 || docker network create kind > /dev/null
    if ! docker inspect gitea > /dev/null 2>&1; then
      # cluster เรียกด้วยชื่อ gitea ส่วนเครื่องเราเรียกที่ localhost:3000
      docker run --detach --name gitea --network kind --publish 127.0.0.1:3000:3000 \
        --volume gitea-data:/var/lib/gitea \
        --env GITEA__security__INSTALL_LOCK=true \
        --env GITEA__database__DB_TYPE=sqlite3 \
        --env GITEA__server__ROOT_URL=http://gitea:3000/ \
        --env GITEA__service__DISABLE_REGISTRATION=true \
        --env GITEA__webhook__ALLOWED_HOST_LIST=private \
        gitea/gitea:29.0.0-rootless > /dev/null
    fi
    docker start gitea > /dev/null
    for _ in $(seq 60); do curl --silent --fail "$GITEA/api/healthz" > /dev/null && break; sleep 1; done
    docker exec gitea gitea admin user create --admin --username "$GIT_USER" --password "$GIT_PASSWORD" \
      --email dev@example.com --must-change-password=false > /dev/null 2>&1 || true
    api GET user > /dev/null
    ./seed.sh
    ;;
  webhook) # แจ้ง Argo CD ทันทีที่มี push แทนการรอรอบถัดไป (ตอน 9.2)
    api POST repos/dev/config/hooks '{"type":"gitea","active":true,"events":["push"],
      "config":{"url":"http://lab-control-plane:30080/api/webhook","content_type":"json"}}' > /dev/null
    echo "ต่อ webhook แล้ว"
    ;;
  stop) docker rm --force --volumes gitea && docker volume rm gitea-data ;;
  *)
    sed -n '3p' "$0"
    exit 2
    ;;
esac
