#!/usr/bin/env bash
# โจทย์ซ่อม Argo CD แต่ละข้อมี Application (drill-N) และโฟลเดอร์ใน repo config (drills/N) ของตัวเอง
# ใช้: ./drill.sh start 3    เปิดโจทย์ข้อ 3
#      ./drill.sh check 3    ตรวจว่าซ่อมสำเร็จไหม
#      ./drill.sh solve 3    ใช้เฉลย
#      ./drill.sh clean 3    ลบทิ้ง
set -euo pipefail
cd "$(dirname "$0")"
source ../env.sh
[[ $# -eq 2 && -d "$2/broken" ]] || { sed -n '3,6p' "$0"; exit 2; }
n=$2 here=$PWD
a() { kubectl -n argocd "$@"; }

push() { # push โฟลเดอร์...  แทนเนื้อหาของ drills/N ใน Git ด้วยไฟล์จากโฟลเดอร์ตามลำดับ
  local tmp
  tmp=$(mktemp -d)
  git clone --quiet --depth 1 "http://$GIT_USER:$GIT_PASSWORD@localhost:3000/dev/config.git" "$tmp"
  rm -rf "$tmp/drills/$n"
  mkdir -p "$tmp/drills/$n"
  for dir in "$@"; do
    for f in "$here/$dir"/*; do
      if [[ -f "$f" && "$f" != */app.yaml ]]; then cp "$f" "$tmp/drills/$n/"; fi
    done
  done
  git -C "$tmp" add .
  if ! git -C "$tmp" diff --cached --quiet; then
    git -C "$tmp" -c user.name=dev -c user.email=dev@example.com commit --quiet --message "drill $n"
    # มีคนอื่น push แซงได้ ให้ดึงมาต่อแล้วลองใหม่
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      git -C "$tmp" push --quiet 2> /dev/null && break
      git -C "$tmp" -c user.name=dev -c user.email=dev@example.com pull --quiet --rebase
    done
  fi
  rm -rf "$tmp"
}
app() { # app โฟลเดอร์   ใช้ app.yaml ของโฟลเดอร์นั้น ถ้าไม่มีใช้แม่แบบ
  local f=app.yaml
  [[ ! -f "$1/app.yaml" ]] || f="$1/app.yaml"
  sed "s/ID/$n/g" "$f" | a apply -f - > /dev/null
}
refresh() { a annotate application "drill-$n" argocd.argoproj.io/refresh=normal --overwrite > /dev/null; }
state() { a get application "drill-$n" -o jsonpath='{.status.sync.status} {.status.health.status} {.status.operationState.phase} {.status.conditions[*].type}'; }
rival() { [[ "$(a get application "drill-$n-copy" --ignore-not-found -o jsonpath='{.spec.source.path}')" == "drills/$n" ]]; }
wait_ok() {
  for _ in $(seq "${WAIT:-60}"); do
    if [[ "$(state)" == "Synced Healthy Succeeded " ]] && ! rival; then return 0; fi
    sleep 1
  done
  return 1
}

case "$1" in
  start)
    if [[ -d "$n/before" ]]; then # ข้อที่เริ่มจากระบบที่ใช้ได้ แล้วค่อยพัง
      push base "$n/before"
      app "$n/before"
      wait_ok
    fi
    push base "$n/broken"
    app "$n/broken"
    refresh
    echo "เริ่มจับเวลา: argocd app get drill-$n"
    ;;
  check)
    refresh
    if wait_ok; then echo "ข้อ $n: ผ่าน"; else echo "ข้อ $n: ยังไม่ผ่าน ($(state))"; exit 1; fi
    ;;
  solve)
    [[ "$n" != 6 ]] || a delete application drill-6-copy
    push base "$n/broken" "$n/fixed"
    app "$n/fixed"
    refresh
    # sync ที่ล้มแล้วกำลังรอลองใหม่ จะลองกับ commit เก่า ต้องหยุดก่อนจึงจะเห็นตัวที่แก้แล้ว
    [[ "$(a get application "drill-$n" -o jsonpath='{.status.operationState.phase}')" != Running ]] \
      || argocd app terminate-op "drill-$n" > /dev/null
    ;;
  clean)
    a delete application --ignore-not-found "drill-$n" "drill-$n-copy"
    kubectl delete namespace --ignore-not-found "gdrill-$n"
    ;;
  *) sed -n '3,6p' "$0"; exit 2 ;;
esac
