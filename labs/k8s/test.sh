#!/usr/bin/env bash
# ตรวจตัวอย่างของบท 8 กับ cluster จริง ใช้โดย CI และรันเองได้
# ใช้: ./test.sh release | network | scale | package | restore
set -euo pipefail
cd "$(dirname "$0")"

step() { printf '\n=== %s\n' "$*"; }
deploy_app() {
  kubectl create namespace shop --dry-run=client -o yaml | kubectl apply -f -
  kubectl label --overwrite namespace shop pod-security.kubernetes.io/enforce=restricted
  kubectl config set-context --current --namespace=shop
  kubectl apply -k kustomize/base
  kubectl rollout status statefulset/redis --timeout=120s
  kubectl rollout status deployment/demo --timeout=120s
}
# รัน load.sh ระหว่างทำคำสั่งที่ส่งมา แล้วต้องไม่มี request ที่พลาด
no_failure() {
  ./load.sh 30 > load.log 2>&1 &
  local load=$!
  sleep 5
  "$@"
  wait "$load"
  cat load.log
  # ต้องมีทั้งคำตอบ 200 และไม่มี FAIL ไฟล์ว่างไม่นับว่าผ่าน
  grep -q ' 200 ' load.log && ! grep -q FAIL load.log
}

case "${1:-}" in
  release)
    deploy_app
    step "เปลี่ยนเวอร์ชันระหว่างมี traffic"
    update() {
      kubectl set image deployment/demo demo=demo:2
      kubectl rollout status deployment/demo --timeout=90s
    }
    no_failure update
    step "เวอร์ชันที่ไม่มีจริง ต้องไม่กระทบผู้ใช้"
    broken() {
      kubectl set image deployment/demo demo=demo:9
      if kubectl rollout status deployment/demo --timeout=15s; then return 1; fi
      kubectl get pods
      kubectl rollout undo deployment/demo
    }
    no_failure broken
    step "ย้ายงานออกจากเครื่อง"
    # เลือกเฉพาะ Pod ที่มี label app เพราะ Pod ของ load.sh ไม่มีใครสร้างแทน drain จึงไม่ยอมลบ
    no_failure kubectl drain lab-worker2 --pod-selector=app --ignore-daemonsets --delete-emptydir-data --timeout=90s
    kubectl uncordon lab-worker2
    ;;
  network)
    deploy_app
    step "NetworkPolicy"
    kubectl run outsider --namespace default --image=redis:8-alpine --command -- sleep 600
    kubectl wait --namespace default --for=condition=Ready pod/outsider --timeout=60s
    ask() { kubectl exec --namespace default outsider -- timeout 5 redis-cli -h redis.shop ping 2>&1 || echo blocked; }
    echo "ก่อน: $(ask)"
    kubectl apply -f examples/networkpolicy.yaml
    sleep 5
    after=$(ask)
    echo "หลัง: $after"
    kubectl exec deployment/demo -- /venv/bin/python -c \
      "import redis; print('demo -> redis:', redis.Redis(host='redis', socket_timeout=3).ping())"
    ./load.sh 3
    [[ "$after" != *PONG* ]]
    step "RBAC"
    kubectl apply -f examples/rbac.yaml
    viewer=--as=system:serviceaccount:shop:viewer
    [[ "$(kubectl auth can-i list pods $viewer)" == yes ]]
    [[ "$(kubectl auth can-i get secrets $viewer || true)" == no ]]
    step "Gateway"
    ./addons.sh gateway > /dev/null
    kubectl apply -f examples/gateway.yaml
    kubectl wait --for=condition=Programmed gateway/web --timeout=180s
    kubectl apply -f examples/canary.yaml
    kubectl rollout status deployment/demo-canary --timeout=90s
    service=$(kubectl -n envoy-gateway-system get service -l gateway.envoyproxy.io/owning-gateway-name=web -o name)
    kubectl -n envoy-gateway-system port-forward "$service" 8888:80 > /dev/null &
    trap 'kill %1' EXIT
    sleep 5
    for _ in $(seq 200); do
      curl --silent --fail -H 'Host: demo.example.com' localhost:8888/version
      echo
    done | grep version | sort | uniq -c | tee canary.log
    [[ "$(wc -l < canary.log)" == 2 ]]
    ;;
  scale)
    ./addons.sh metrics > /dev/null
    deploy_app
    kubectl apply -f examples/hpa.yaml
    ./load.sh 75 > load.log 2>&1 &
    for _ in $(seq 10); do sleep 10; kubectl get hpa demo --no-headers; done
    cat load.log
    (($(kubectl get hpa demo -o jsonpath='{.status.currentReplicas}') > 3))
    ;;
  package)
    step "Kustomize"
    kubectl apply -k kustomize/dev
    kubectl apply -k kustomize/prod
    kubectl -n dev rollout status deployment/demo --timeout=120s
    kubectl -n prod rollout status deployment/demo --timeout=120s
    step "Helm"
    helm lint chart
    helm install shop chart --namespace web --create-namespace --wait --timeout 90s
    helm upgrade shop chart --namespace web --set-string image.tag=2 --wait --timeout 90s
    if helm upgrade shop chart --namespace web --set-string image.tag=9 --wait --timeout 20s --rollback-on-failure; then
      exit 1
    fi
    # ต้องล้มเพราะ image ผิดแล้วย้อนกลับเอง ไม่ใช่ล้มเพราะเรื่องอื่น
    helm history shop --namespace web | tee helm.log
    grep -q 'Rollback to 2' helm.log
    [[ "$(kubectl -n web get deployment shop -o jsonpath='{.spec.template.spec.containers[0].image}')" == demo:2 ]]
    ;;
  restore)
    deploy_app
    ./etcd.sh backup
    kubectl delete deployment demo
    ./etcd.sh restore
    kubectl rollout restart deployment/demo
    kubectl rollout status deployment/demo --timeout=120s
    ./load.sh 3
    ;;
  *)
    sed -n '3p' "$0"
    exit 2
    ;;
esac
