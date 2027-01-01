#!/usr/bin/env bash
# ลบ bucket ของ lab พร้อม "ทุกเวอร์ชัน" ของทุกไฟล์ กู้คืนไม่ได้  ใช้: ./down.sh [--yes]
cd "$(dirname "$0")" || exit 1
source ../lib.sh
source ./bucket.sh

aws s3api head-bucket --bucket "$bucket" > /dev/null 2>&1 || { echo "ไม่มี $bucket แล้ว"; exit 0; }
aws s3 ls "s3://$bucket" --recursive --summarize | tail -n 3
if [[ "${1:-}" != --yes ]]; then
  read -r -p "ลบ $bucket ถาวรไหม (พิมพ์ yes) " answer
  [[ "$answer" == yes ]] || die "ยกเลิก"
fi
while :; do # bucket ที่เปิด versioning ต้องลบทั้งทุกเวอร์ชันและ delete marker ทีละไม่เกิน 1000
  batch="$(aws s3api list-object-versions --bucket "$bucket" --max-items 500 --output json |
    python3 -c 'import json, sys
page = json.load(sys.stdin)
items = (page.get("Versions") or []) + (page.get("DeleteMarkers") or [])
print(json.dumps({"Quiet": True, "Objects": [{"Key": i["Key"], "VersionId": i["VersionId"]} for i in items]}) if items else "")')"
  [[ -n "$batch" ]] || break
  aws s3api delete-objects --bucket "$bucket" --delete "$batch" > /dev/null
done
aws s3api delete-bucket --bucket "$bucket"
echo "ลบ $bucket แล้ว"
