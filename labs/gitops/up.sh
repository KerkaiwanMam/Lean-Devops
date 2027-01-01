#!/usr/bin/env bash
# เปิดทั้ง lab: cluster, image, Git server และ Argo CD   ใช้: ./up.sh
set -euo pipefail
cd "$(dirname "$0")"

../k8s/up.sh
docker build --quiet --build-arg APP_VERSION=3 --tag demo:3 ../demo
docker build --quiet --tag demo:flaky flaky
kind load docker-image demo:3 demo:flaky --name lab
./git-server.sh start

# --server-side เพราะ CRD ของ ApplicationSet ใหญ่เกิน annotation ของ apply แบบเดิม
kubectl apply --server-side --force-conflicts -k argocd > /dev/null
for d in server repo-server applicationset-controller redis; do
  kubectl -n argocd rollout status "deployment/argocd-$d" --timeout=240s
done
kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=240s

# ให้คำสั่ง argocd ใช้ได้เลย
source env.sh
password=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)
argocd login --username admin --password "$password"
echo "หน้าเว็บ: kubectl -n argocd port-forward service/argocd-server 8080:80 แล้วเปิด http://localhost:8080"
echo "ผู้ใช้ admin รหัสผ่าน $password"
echo "เปิดใช้ค่าของ lab ใน terminal นี้: source env.sh"
