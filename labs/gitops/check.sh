#!/usr/bin/env bash
# ตรวจ repo config ก่อน merge: ทุกโฟลเดอร์ต้อง render ได้ และถูกตาม schema ของ Kubernetes
# ใช้: ./check.sh [โฟลเดอร์ของ repo]
set -euo pipefail
cd "${1:-.}"
bad=0
while IFS= read -r file; do
  dir=$(dirname "$file")
  echo "== $dir"
  # -ignore-missing-schemas เพราะ CRD เช่น Rollout ไม่มีใน schema มาตรฐาน
  kubectl kustomize "$dir" \
    | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version 1.37.0 || bad=1
done < <(find . -name kustomization.yaml -not -path './.git/*' | sort)
if grep -rnE '^kind: Secret$|^secretGenerator:' --include='*.yaml' .; then
  echo "พบ Secret ที่อ่านได้ใน Git"
  bad=1
fi
exit "$bad"
