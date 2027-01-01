#!/usr/bin/env bash
# โจทย์ซ่อม Kubernetes แต่ละข้ออยู่ใน namespace ของตัวเอง
# ใช้: ./drill.sh start 3    เปิดโจทย์ข้อ 3
#      ./drill.sh check 3    ตรวจว่าซ่อมสำเร็จไหม
#      ./drill.sh solve 3    ใช้เฉลย
#      ./drill.sh clean 3    ลบทิ้ง
set -euo pipefail
cd "$(dirname "$0")"

[[ $# -eq 2 && -d "$2" ]] || { sed -n '3,6p' "$0"; exit 2; }
ns="drill-$2"
k() { kubectl --namespace "$ns" "$@"; }

case "$1" in
  start)
    kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f - > /dev/null
    # ข้อ 11 อยู่ใน namespace ที่ตั้งกฎความปลอดภัยไว้
    [[ "$2" != 11 ]] || kubectl label --overwrite namespace "$ns" \
      pod-security.kubernetes.io/enforce=restricted > /dev/null
    k apply -f "$2/broken.yaml" 2> /dev/null
    echo "เริ่มจับเวลา: kubectl -n $ns get pods"
    ;;
  check)
    { k wait deployment --all --for=condition=Available --timeout="${WAIT:-40s}" &&
      k rollout status deployment/demo --timeout="${WAIT:-40s}"; } > /dev/null || { echo "ข้อ $2: Pod ยังไม่พร้อม"; exit 1; }
    # สร้างลิงก์ 1 อัน แล้วเปิด 10 ครั้งผ่าน Service ต้องเจอทุกครั้ง
    k apply -f check.yaml > /dev/null
    k wait --for=condition=Ready pod/check --timeout=40s > /dev/null
    if k exec check -- /venv/bin/python -c "$(cat check.py)"; then
      echo "ข้อ $2: ผ่าน"
    else
      echo "ข้อ $2: Pod พร้อม แต่แอปยังใช้ไม่ได้"
      exit 1
    fi
    ;;
  solve)
    # PVC แก้ storageClassName ไม่ได้หลังสร้าง ต้องลบแล้วสร้างใหม่
    [[ "$2" != 7 ]] || k delete deployment/demo pvc/data
    k apply -f "$2/fixed.yaml"
    ;;
  clean) kubectl delete namespace "$ns" ;;
  *) sed -n '3,6p' "$0"; exit 2 ;;
esac
