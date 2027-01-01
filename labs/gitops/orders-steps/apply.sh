#!/usr/bin/env bash
# ใส่หนึ่งขั้นลงใน repo config แล้ว push พร้อมนับว่าแอปพลาดกี่ครั้งระหว่างนั้น
# ใช้: ./apply.sh rename | 1-expand | 2-write-both | 3-read-new | 4-write-new | 5-contract
#      ./apply.sh reset    เริ่มใหม่ตั้งแต่ database ว่าง
set -euo pipefail
cd "$(dirname "$0")"
repo=../work/config
if [[ "${1:-}" == reset ]]; then
  git -C "$repo" pull --quiet
  rm -rf "$repo/orders"
  cp -R ../config/orders "$repo/orders"
  git -C "$repo" add .
  git -C "$repo" diff --cached --quiet || git -C "$repo" commit --quiet --message "orders: เริ่มใหม่"
  git -C "$repo" push --quiet 2>&1 | sed '/^remote:/d'
  kubectl -n argocd delete application orders --ignore-not-found
  kubectl delete namespace orders --ignore-not-found
  # หลังตอน 9.6 แอป root จะสร้าง orders กลับมาให้เอง
  kubectl -n argocd get application orders > /dev/null 2>&1 || kubectl apply -f ../config/argocd/orders.yaml
  for _ in 1 2 3 4 5 6; do # ต้อง sync เต็มรอบ เพราะ selfHeal ไม่รัน hook
    argocd app sync orders --timeout 100 > /dev/null 2>&1 && break
    argocd app terminate-op orders > /dev/null 2>&1 || true
    sleep 5
  done
  argocd app wait orders --sync --health --operation --timeout 60 > /dev/null
  exit
fi
[[ -d "${1:-}" ]] || { sed -n '3,4p' "$0"; exit 2; }
git -C "$repo" pull --quiet
for file in "$1"/*; do
  name=$(basename "$file")
  if [[ "$name" == *.sql ]]; then
    cp "$file" "$repo/orders/sql/"
    list="$repo/orders/kustomization.yaml"
    if ! grep -q "sql/$name" "$list"; then # ต่อท้ายไฟล์ SQL ตัวสุดท้าย
      last=$(grep -n '^      - sql/' "$list" | tail -1 | cut -d: -f1)
      { head -n "$last" "$list"; echo "      - sql/$name"; tail -n "+$((last + 1))" "$list"; } > "$list.new"
      mv "$list.new" "$list"
    fi
  else
    cp "$file" "$repo/orders/"
  fi
done
git -C "$repo" add .
git -C "$repo" commit --quiet --message "orders: $1"
revision=$(git -C "$repo" rev-parse HEAD)

kubectl -n orders logs --selector app=orders --follow --tail 0 --max-log-requests 20 > before.log 2> /dev/null &
trap 'kill %1 2> /dev/null || true' EXIT
git -C "$repo" push --quiet 2>&1 | sed '/^remote:/d'
argocd app get orders --refresh > /dev/null
argocd app wait orders --sync --health --operation --timeout 120 > /dev/null || echo "sync ไม่สำเร็จ"
sleep 3
kubectl -n orders logs job/migrate --tail 20
echo "commit ${revision:0:7}: เวอร์ชันเดิมสำเร็จ $(grep -c '^OK' before.log || true) ครั้ง พลาด $(grep -c '^FAIL' before.log || true) ครั้ง"
