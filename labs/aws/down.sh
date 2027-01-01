#!/usr/bin/env bash
# ลบทุกอย่างที่ up.sh สร้าง รันซ้ำได้  ใช้: ./down.sh
cd "$(dirname "$0")" || exit 1
source ./lib.sh
source ./network.sh

mapfile -t instances < <(instance_id)
if (( ${#instances[@]} )); then
  echo "ลบ EC2: ${instances[*]}"
  aws ec2 terminate-instances --instance-ids "${instances[@]}" > /dev/null
  aws ec2 wait instance-terminated --instance-ids "${instances[@]}"
fi

delete_network

echo "ลบ IAM role"
delete_ec2_role
rm -f "${FAULT_FILE:-.fault}"

./leftovers.sh
