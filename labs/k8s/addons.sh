#!/usr/bin/env bash
# ติดตั้งของเสริมที่บางตอนต้องใช้  ใช้: ./addons.sh metrics | gateway
set -euo pipefail

case "${1:-}" in
  metrics) # kubectl top และ HPA (ตอน 8.7)
    kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/download/v0.9.2/components.yaml
    # kubelet ของ kind ใช้ใบรับรองที่เซ็นเอง ห้ามใส่ตัวเลือกนี้ในระบบจริง
    kubectl -n kube-system patch deployment metrics-server --type=json \
      -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
    kubectl -n kube-system rollout status deployment/metrics-server --timeout=120s
    ;;
  gateway) # Gateway API (ตอน 8.3)
    kubectl apply --server-side -f https://github.com/envoyproxy/gateway/releases/download/v1.10.1/install.yaml
    kubectl -n envoy-gateway-system rollout status deployment/envoy-gateway --timeout=180s
    ;;
  *)
    sed -n '2p' "$0"
    exit 2
    ;;
esac
