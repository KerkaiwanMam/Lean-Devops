#!/usr/bin/env bash
# เปิด EKS จริงและใส่แอป demo (ตอน 8.16)  *** เสียเงินราวชั่วโมงละ 0.42 ดอลลาร์ ***
# ใช้: aws login แล้ว ./up.sh   จบงานต้อง ./down.sh เสมอ
set -euo pipefail
cd "$(dirname "$0")"
region=ap-southeast-1
export AWS_REGION="$region" AWS_PAGER=""

for tool in terraform aws kubectl docker; do command -v "$tool" > /dev/null || { echo "ไม่มี $tool"; exit 1; }; done
if [[ -n "${AWS_ENDPOINT_URL:-}" ]]; then echo "กำลังชี้ไป AWS จำลอง เปิด terminal ใหม่ก่อน"; exit 1; fi
aws sts get-caller-identity --query Arn --output text
my_ip="$(curl --fail --silent https://checkip.amazonaws.com)"
read -r -p "จะสร้าง EKS ในบัญชีนี้ เปิดให้เฉพาะ $my_ip และเริ่มเสียเงิน พิมพ์ yes เพื่อไปต่อ: " answer
[[ "$answer" == yes ]] || exit 1

# 1. ของบน AWS ใช้เวลาราว 15 นาที
terraform -chdir=infra init -lockfile=readonly
terraform -chdir=infra apply -var "allowed_cidrs=[\"$my_ip/32\"]"
cluster="$(terraform -chdir=infra output -raw cluster_name)"
repository="$(terraform -chdir=infra output -raw repository_url)"

# 2. image: tag เปลี่ยนไม่ได้ มีแล้วจึงไม่ส่งซ้ำ
if ! aws ecr describe-images --repository-name "${repository#*/}" --image-ids imageTag=v1 > /dev/null 2>&1; then
  aws ecr get-login-password | docker login --username AWS --password-stdin "${repository%%/*}"
  docker build --platform linux/amd64 --build-arg APP_VERSION=1 --tag "$repository:v1" ../demo
  docker push "$repository:v1"
fi

# 3. ของใน cluster: ของทั้ง cluster ก่อน แล้วค่อยแอป
aws eks update-kubeconfig --name "$cluster" --alias "$cluster"
kube() { kubectl --context "$cluster" "$@"; }
kubectl kustomize platform | sed "s#203.0.113.7/32#$my_ip/32#" | kube apply -f -
kubectl kustomize shop | sed "s#123456789012.dkr.ecr.$region.amazonaws.com/lean-devops-eks/demo#$repository#" | kube apply -f -
kube -n shop rollout status statefulset/redis --timeout=10m # รอบแรกรอเครื่องเปิดด้วย
kube -n shop rollout status deployment/demo --timeout=10m
kube -n shop wait ingress/demo --for=jsonpath='{.status.loadBalancer.ingress[0].hostname}' --timeout=5m
host="$(kube -n shop get ingress demo -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')"
echo "รอ DNS ของ load balancer"
for _ in $(seq 60); do curl --fail --silent --max-time 5 "http://$host/healthz" && break; sleep 5; done
printf '\nพร้อมแล้ว: http://%s/version\nเสร็จแล้วอย่าลืม ./down.sh\n' "$host"
