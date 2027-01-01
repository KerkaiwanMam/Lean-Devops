#!/usr/bin/env bash
# การทดลองประกอบบท 5.10 และ 5.12  ใช้: ./experiment.sh queue | backup
set -euo pipefail
cd "$(dirname "$0")"
source ./lib.sh

why() { api "$base/queue/api/json" | python3 -c '
import json, sys
for i in json.load(sys.stdin)["items"]: print("  ", i["task"].get("name") or "ขั้นใน pipeline", "->", i.get("why"))'; }

# สร้าง job จาก pipeline ที่ส่งมาตรง ๆ  (stdin ใช้ส่งรหัสผ่านไปแล้ว จึงส่ง XML ผ่านไฟล์)
make_job() {
  local xml
  xml="$(mktemp)"
  python3 - "$2" > "$xml" <<'PY'
import sys
from xml.sax.saxutils import escape
print(f'''<?xml version="1.1" encoding="UTF-8"?>
<flow-definition><definition class="org.jenkinsci.plugins.workflow.cps.CpsFlowDefinition">
<script>{escape(sys.argv[1])}</script><sandbox>true</sandbox></definition></flow-definition>''')
PY
  post --header "Content-Type: application/xml; charset=utf-8" --data-binary "@$xml" "$base/createItem?name=$1"
  rm -f "$xml"
}

builds() { api "$base/job/demo/api/json?tree=builds%5Bnumber,result%5D" \
  | python3 -c 'import json,sys; print([(b["number"], b["result"]) for b in json.load(sys.stdin)["builds"]])'; }

case "${1:-}" in
  queue)
    docker compose stop agent
    make_job waits "pipeline { agent { label 'docker' }
      stages { stage('x') { steps { echo 'ได้ agent แล้ว' } } } }"
    make_job wrong "pipeline { agent { label 'gpu' }
      stages { stage('x') { steps { echo 'hi' } } } }"
    post "$base/job/waits/build"
    post "$base/job/wrong/build"
    for _ in 1 2 3; do sleep 12; echo "คิวตอนนี้:"; why; done
    docker compose start agent
    for _ in $(seq 40); do
      sleep 3
      [[ "$(api "$base/job/waits/1/api/json" | field result)" == SUCCESS ]] && break
    done
    echo "หลังเปิด agent:"; why
    api "$base/job/waits/1/consoleText"
    post "$base/job/wrong/1/stop"
    ;;
  backup)
    echo "ก่อน: $(builds)"
    mkdir -p backup
    docker compose stop jenkins
    docker run --rm -v jenkins_jenkins-home:/data:ro -v "$PWD/backup":/backup alpine \
      tar czf /backup/jenkins.tgz --exclude=./workspace --exclude=./secrets --exclude='./secret.key*' -C /data .
    ls -lh backup
    docker compose rm --force jenkins
    docker volume rm jenkins_jenkins-home
    docker compose up --detach --wait --wait-timeout 300 jenkins
    echo "เปิดใหม่โดยไม่กู้: $(builds)"
    docker compose stop jenkins
    docker run --rm -v jenkins_jenkins-home:/data -v "$PWD/backup":/backup:ro alpine \
      tar xzf /backup/jenkins.tgz -C /data
    docker compose up --detach --wait --wait-timeout 300 jenkins
    echo "หลังกู้: $(builds)"
    ;;
  *)
    echo "ใช้: $0 queue | backup" >&2
    exit 2
    ;;
esac
