#!/usr/bin/env bash
# kind + kube-prometheus-stack + แอปของ lab  ต้องมี memory ว่างราว 4 GB
set -euo pipefail
cd "$(dirname "$0")"
CHART=${CHART:-https://github.com/prometheus-community/helm-charts/releases/download/kube-prometheus-stack-97.3.1/kube-prometheus-stack-97.3.1.tgz}

kind get clusters 2> /dev/null | grep -x obs > /dev/null || kind create cluster --name obs --config ../../k8s/kind.yaml
kubectl config use-context kind-obs > /dev/null
[ -n "${SKIP_BUILD:-}" ] || docker build -q -t obs-app:1 ../app
kind load docker-image obs-app:1 --name obs

helm upgrade --install mon "$CHART" --namespace monitoring --create-namespace \
  --values values.yaml ${EXTRA_VALUES:+--values "$EXTRA_VALUES"} --wait --timeout 8m
kubectl apply -f app.yaml -f monitor.yaml
kubectl -n shop wait --for=condition=Available deployment --all --timeout=180s

cat <<'TXT'

เปิดในหน้าต่างแยก แล้วเข้า http://localhost:3001 (admin / lab-only)
  kubectl -n monitoring port-forward svc/mon-grafana 3001:80
  kubectl -n monitoring port-forward svc/mon-kube-prometheus-stack-prometheus 9091:9090
TXT
