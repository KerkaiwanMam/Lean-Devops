#!/usr/bin/env bash
# หาของที่ยังเสียเงินอยู่ใน region นี้ทั้งหมด ไม่ใช่เฉพาะของ lab  อ่านอย่างเดียว ไม่ลบอะไร
# ใช้: ./leftovers.sh   จบด้วย 1 ถ้าเจอ
set -euo pipefail
export AWS_REGION="${AWS_REGION:-ap-southeast-1}" AWS_PAGER=""
found=0
look() { # look <ชื่อ> <คำสั่ง aws ...>  ถามไม่สำเร็จต้องหยุด ไม่ใช่นับว่าไม่มี
  local name="$1" output
  shift
  output="$(aws "$@" --output text)" || { echo "ถามเรื่อง $name ไม่สำเร็จ ยังสรุปไม่ได้"; exit 2; }
  output="$(tr '\t' '\n' <<< "$output" | grep -vE '^(None)?$' || true)"
  [[ -n "$output" ]] || { printf '%-16s ไม่มี\n' "$name"; return; }
  found=1
  printf '%-16s เจอ %s\n' "$name" "$(wc -l <<< "$output" | tr -d ' ')"
  while IFS= read -r line; do printf '    %s\n' "$line"; done <<< "$output"
}

echo "ตรวจ $AWS_REGION"
look "EKS cluster" eks list-clusters --query 'clusters[]'
look "EC2" ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query 'Reservations[].Instances[].InstanceId'
look "load balancer" elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName'
look "NAT Gateway" ec2 describe-nat-gateways --filter Name=state,Values=pending,available --query 'NatGateways[].NatGatewayId'
look "Elastic IP" ec2 describe-addresses --query 'Addresses[].PublicIp'
look "EBS" ec2 describe-volumes --query 'Volumes[].VolumeId'
look "ECR" ecr describe-repositories --query 'repositories[].repositoryName'
# cluster ที่ลบแล้วยังโผล่ใน list ได้ จึงนับเฉพาะที่ยังเปิดอยู่
mapfile -t ecs < <(aws ecs list-clusters --query 'clusterArns[]' --output text | tr '\t' '\n' | grep arn: || true)
if ((${#ecs[@]})); then
  look "ECS cluster" ecs describe-clusters --clusters "${ecs[@]}" --query "clusters[?status=='ACTIVE'].clusterName"
fi

if ((found)); then
  echo; echo "ยังมีของเหลือ ดูทีละอย่างว่าเป็นของ lab หรือของงานอื่น ก่อนลบ"
  exit 1
fi
echo; echo "เกลี้ยงแล้ว พรุ่งนี้เปิด Billing ดูซ้ำอีกครั้ง"
