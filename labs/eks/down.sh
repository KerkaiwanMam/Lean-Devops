#!/usr/bin/env bash
# ลบทุกอย่างตามลำดับที่ไม่ทิ้งของค้าง แล้วตรวจว่าเกลี้ยงจริง (ตอน 8.16)
set -euo pipefail
cd "$(dirname "$0")"
export AWS_REGION=ap-southeast-1 AWS_PAGER=""
cluster=lean-devops-eks
kube() { kubectl --context "$cluster" "$@"; }

# 1. ของที่ Kubernetes สร้าง Terraform ไม่รู้จัก ต้องให้ cluster ลบเองตอนที่ยังมีชีวิต
# cluster ยังอยู่แต่ติดต่อไม่ได้ต้องหยุด ถ้าข้ามไป load balancer กับ disk จะกลายเป็นของค้าง
if aws eks list-clusters --query 'clusters[]' --output text | grep -qw "$cluster"; then
  aws eks update-kubeconfig --name "$cluster" --alias "$cluster" > /dev/null
  kube get namespaces > /dev/null || { echo "ติดต่อ cluster ไม่ได้ IP ของคุณเปลี่ยนหรือเปล่า รัน terraform apply ใน infra/ ด้วย IP ใหม่ก่อน"; exit 1; }
  kube -n shop delete ingress --all --timeout=10m # จบเมื่อ load balancer หายจริง
  kube delete namespace shop --ignore-not-found --timeout=10m # PVC ไปด้วย แล้ว EBS ถูกลบตาม
  for _ in $(seq 60); do [[ -z "$(kube get pv -o name)" ]] && break; sleep 5; done
  [[ -z "$(kube get pv -o name)" ]] || { echo "ยังมี PersistentVolume ค้าง แก้ก่อนลบ cluster"; exit 1; }
fi

# 2. ที่เหลือเป็นของ Terraform
terraform -chdir=infra destroy -var 'allowed_cidrs=["203.0.113.7/32"]'
kubectl config delete-context "$cluster" > /dev/null 2>&1 || true

# 3. อย่าเชื่อคำว่า complete ไปถาม AWS เอง
./leftovers.sh
