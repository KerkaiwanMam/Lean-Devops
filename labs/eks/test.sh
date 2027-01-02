#!/usr/bin/env bash
# ทดสอบ lab EKS โดยไม่แตะ AWS จริง
# ต้องมี: terraform, kubectl, kubeconform, AWS CLI และ pip install 'moto[server]==5.2.7'  ชุด kind ต้องมี kind กับ docker
# ใช้: ./test.sh <static|terraform|tools|aws|kind>  เปิดหลายชุดพร้อมกันได้
set -euo pipefail
cd "$(dirname "$0")"
export TF_IN_AUTOMATION=true TF_INPUT=false TF_CLI_ARGS="-no-color"
tmp="$(mktemp -d)"
server=""
trap 'if [[ -n "$server" ]]; then kill "$server"; fi; rm -rf "$tmp"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
step() { printf '\n=== %s\n' "$*"; }
# refused <ข้อความที่ต้องเห็น> <คำสั่ง...>  ต้องจบด้วยความล้มเหลว และด้วยเหตุผลที่ตั้งใจ
refused() {
  local want="$1" output
  shift
  if output="$("$@" 2>&1)"; then echo "$output"; fail "ต้องไม่ผ่าน: $*"; fi
  echo "$output"
  grep -qF "$want" <<< "$output" || fail "ไม่ผ่านด้วยเหตุผลอื่น: $*"
}
render() { kubectl kustomize "$1" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version 1.37.0; }

case "${1:-}" in
  static)
    terraform fmt -check -recursive .
    render platform
    render shop
    # ค่าตัวอย่างใน kustomization ต้องตรงกับที่ up.sh แทนที่ ไม่อย่างนั้นจะไปดึง image จากบัญชีตัวอย่าง
    kubectl kustomize shop | grep -q '123456789012.dkr.ecr.ap-southeast-1.amazonaws.com/lean-devops-eks/demo:v1' || fail "image ไม่ตรงกับ up.sh"
    kubectl kustomize platform | grep -q '203.0.113.7/32' || fail "IP ไม่ตรงกับ up.sh"
    ;;
  terraform)
    for dir in infra nodegroup ecs; do
      step "$dir"
      (
        cd "$dir"
        terraform init -backend=false -lockfile=readonly > /dev/null
        terraform validate
        [[ ! -d tests ]] || terraform test
      )
    done
    ;;
  tools)
    step "กฎลบ image"
    ./registry/lifecycle.py infra/lifecycle.json
    refused "อันตราย: ลบ image ที่ใช้งานอยู่ 2 ตัว" ./registry/lifecycle.py drills/lifecycle-a.json
    refused "อันตราย: ลบ image ที่ใช้งานอยู่ 1 ตัว" ./registry/lifecycle.py drills/lifecycle-b.json
    step "ค่าใช้จ่าย"
    ./cost/cost.py day
    ./cost/cost.py month
    ;;
  aws)
    EMULATOR_PORT=$((20000 + RANDOM % 20000))
    export EMULATOR_PORT
    # shellcheck source=labs/terraform/env.sh
    source ../terraform/env.sh
    MOTO_IAM_LOAD_MANAGED_POLICIES=true HTTP_PROXY="" moto_server -p "$EMULATOR_PORT" > "$tmp/emulator.log" 2>&1 &
    server=$!
    for _ in $(seq 60); do curl --silent --output /dev/null "$AWS_ENDPOINT_URL/moto-api/" && break; sleep 0.5; done
    mkdir "$tmp/labs"
    cp -R ../terraform ../eks "$tmp/labs/"
    here="$PWD"

    step "บัญชีว่างต้องเกลี้ยง"
    ./leftovers.sh
    step "ถาม AWS ไม่ได้ ต้องไม่สรุปว่าเกลี้ยง"
    refused "ยังสรุปไม่ได้" env AWS_ENDPOINT_URL=http://127.0.0.1:1 AWS_MAX_ATTEMPTS=1 ./leftovers.sh

    # load balancer ใช้เวลาหนึ่งนาที ทำ EKS ไปพร้อมกัน
    cd "$tmp/labs/eks/ecs"
    export TF_VAR_image=123456789012.dkr.ecr.ap-southeast-1.amazonaws.com/demo:v1
    terraform init -lockfile=readonly > /dev/null
    terraform apply -auto-approve > apply.log 2>&1 &
    ecs=$!

    # AWS จำลองไม่มี access entry กับ Pod Identity จึงสร้างเฉพาะส่วนที่เหลือของ EKS
    step "EKS: สร้างส่วนที่ AWS จำลองรองรับ แล้ว plan ซ้ำ"
    cd ../infra
    terraform init -lockfile=readonly > /dev/null
    part=(-target=module.network -target=aws_eks_cluster.main -target=aws_ecr_lifecycle_policy.demo -target=aws_iam_role_policy.greeter)
    terraform apply -auto-approve "${part[@]}" > apply.log 2>&1 || { cat apply.log; fail "eks apply"; }
    grep 'Apply complete' apply.log
    terraform plan -target=module.network > plan.log
    grep -q 'No changes' plan.log || { cat plan.log; fail "apply ซ้ำแล้ว network เปลี่ยน ป้ายของ load balancer อาจหลุด"; }
    aws ec2 describe-subnets --filters Name=tag-key,Values=kubernetes.io/role/elb --query 'length(Subnets)' | grep -qx 2 || fail "public subnet ไม่มีป้าย"

    step "ECS: สร้างได้ทั้งชุด"
    wait "$ecs" || { cat ../ecs/apply.log; fail "ecs apply"; }
    grep -A 3 'Apply complete' ../ecs/apply.log

    step "ของที่เหลือต้องเห็นครบ"
    refused "ยังมีของเหลือ" "$here/leftovers.sh" | tee "$tmp/left.log"
    for name in "EKS cluster" "load balancer" "NAT Gateway" "Elastic IP" "ECR" "ECS cluster"; do
      grep -q "^$name .*เจอ" "$tmp/left.log" || fail "ไม่เห็น $name"
    done

    step "ลบแล้วต้องเกลี้ยง"
    terraform destroy -auto-approve > destroy.log 2>&1 || { cat destroy.log; fail "eks destroy"; }
    (cd ../ecs; terraform destroy -auto-approve > destroy.log 2>&1) || fail "ecs destroy"
    "$here/leftovers.sh"
    ;;
  kind)
    step "token ของ Pod กับ trust policy"
    ./identity/token.sh shop greeter
    refused "sub: token มี" ./identity/token.sh shop other
    refused "aud: token มี" ./identity/token.sh shop greeter identity/trust.json https://kubernetes.default.svc.cluster.local
    refused "sub: token มี" ./identity/token.sh shop greeter drills/trust-a.json
    refused "(StringEquals)" ./identity/token.sh shop other drills/trust-b.json
    ./identity/token.sh default random drills/trust-c.json | tee "$tmp/c.log"
    grep -q "อันตราย" "$tmp/c.log"

    step "NodePool กับ schema จริงของ Karpenter"
    kubectl apply -f "https://raw.githubusercontent.com/kubernetes-sigs/karpenter/v1.16.0/pkg/apis/crds/karpenter.sh_nodepools.yaml"
    kubectl wait --for=condition=Established crd/nodepools.karpenter.sh --timeout=60s
    kubectl apply --dry-run=server -f platform/nodepool.yaml

    step "แอปชุดของ EKS บน kind: ค้างตรงส่วนที่เป็นของ AWS"
    kubectl apply -f platform/storage.yaml
    # kind ไม่มี CRD ของ EKS จึงใส่ IngressClass เปล่า ๆ แทน
    kubectl create -f - <<< '{"apiVersion":"networking.k8s.io/v1","kind":"IngressClass","metadata":{"name":"alb"},"spec":{"controller":"eks.amazonaws.com/alb"}}'
    kubectl kustomize shop | sed 's#123456789012.dkr.ecr.ap-southeast-1.amazonaws.com/lean-devops-eks/demo:v1#demo:1#' | kubectl apply -f -
    sleep 20
    kubectl -n shop get pvc,ingress,pods
    kubectl -n shop describe pvc | sed -n '/^Events/,$p'
    kubectl -n shop get pvc -o jsonpath='{.items[0].status.phase}' | grep -qx Pending || fail "PVC ต้อง Pending เพราะไม่มีตัวสร้าง disk ของ EKS"

    step "เปลี่ยนเฉพาะ StorageClass แล้วต้องทำงานทั้งชุด"
    kubectl -n shop delete statefulset redis
    kubectl -n shop delete pvc --all
    kubectl delete storageclass auto-ebs
    kubectl kustomize shop | sed 's#123456789012.dkr.ecr.ap-southeast-1.amazonaws.com/lean-devops-eks/demo:v1#demo:1#' | kubectl apply -f - > /dev/null
    kubectl -n shop rollout status statefulset/redis --timeout=180s
    kubectl -n shop rollout status deployment/demo --timeout=180s
    kubectl -n shop get pvc,ingress,pods

    step "โจทย์ PVC"
    kubectl apply -f drills/pvc.yaml
    sleep 8
    kubectl describe pvc broken | sed -n '/^Events/,$p'
    kubectl get pvc broken -o jsonpath='{.status.phase}' | grep -qx Pending
    ;;
  *)
    sed -n '2,4p' "$0"
    exit 2
    ;;
esac
echo; echo "ผ่าน: $1"
