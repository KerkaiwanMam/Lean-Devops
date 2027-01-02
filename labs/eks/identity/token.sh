#!/usr/bin/env bash
# ขอ token แบบเดียวกับที่ EKS ใส่ให้ Pod แล้วลองสวม role (ใช้ cluster ในเครื่อง ไม่แตะ AWS)
# ใช้: ./token.sh [namespace] [serviceaccount] [trust.json] [audience]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
namespace="${1:-shop}" account="${2:-greeter}" trust="${3:-$here/trust.json}" audience="${4:-sts.amazonaws.com}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

kubectl get namespace "$namespace" > /dev/null 2>&1 || kubectl create namespace "$namespace" > /dev/null
kubectl get serviceaccount "$account" -n "$namespace" > /dev/null 2>&1 \
  || kubectl create serviceaccount "$account" -n "$namespace" > /dev/null
(umask 077; kubectl create token "$account" -n "$namespace" --audience "$audience" --duration 10m > "$tmp/token")
# public key ที่ใครก็อ่านได้ EKS เปิดไว้บนอินเทอร์เน็ตให้ AWS มาอ่าน
kubectl get --raw /openid/v1/jwks > "$tmp/jwks"
python3 "$here/check.py" "$trust" "$tmp/token" "$tmp/jwks"
