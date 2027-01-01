#!/usr/bin/env bash
# ติดตั้งของเสริมที่บางตอนต้องใช้
# ใช้: ./addons.sh rollouts | sealed | eso
set -euo pipefail
cd "$(dirname "$0")"

case "${1:-}" in
  rollouts) # Argo Rollouts กับ Prometheus (ตอน 9.8)
    kubectl create namespace argo-rollouts --dry-run=client -o yaml | kubectl apply -f -
    kubectl -n argo-rollouts apply --server-side -f https://github.com/argoproj/argo-rollouts/releases/download/v1.11.0/install.yaml
    kubectl apply -f monitoring/prometheus.yaml
    kubectl -n argo-rollouts rollout status deployment/argo-rollouts --timeout=180s
    kubectl -n monitoring rollout status deployment/prometheus --timeout=180s
    ;;
  sealed) # Sealed Secrets (ตอน 9.7)
    kubectl apply -f https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.41.2/controller.yaml
    kubectl -n kube-system rollout status deployment/sealed-secrets-controller --timeout=180s
    ;;
  eso) # External Secrets Operator กับ AWS Secrets Manager จำลอง (ตอน 9.7)
    # ไฟล์สำเร็จรูปนี้ลงใน namespace default ระบบจริงนิยมลงด้วย Helm ใน namespace ของตัวเอง
    kubectl apply --server-side -f https://github.com/external-secrets/external-secrets/releases/download/v3.0.0/external-secrets.yaml
    kubectl apply -f eso/aws-emulator.yaml
    # มีไว้ให้ ESO คุยกับตัวจำลองแทน AWS บัญชีจริงไม่ต้องตั้ง
    aws=http://aws.aws-lab:5000
    kubectl -n default set env deployment/external-secrets AWS_SECRETSMANAGER_ENDPOINT=$aws AWS_STS_ENDPOINT=$aws
    kubectl -n aws-lab rollout status deployment/aws --timeout=180s
    for d in external-secrets external-secrets-webhook external-secrets-cert-controller; do
      kubectl -n default rollout status "deployment/$d" --timeout=180s
    done
    ;;
  *)
    sed -n '3p' "$0"
    exit 2
    ;;
esac
