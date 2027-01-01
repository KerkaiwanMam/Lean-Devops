#!/usr/bin/env bash
# ตรวจตัวอย่างของบท 9 กับ cluster จริง ใช้โดย CI และรันเองได้ แต่ละชุดควรเริ่มจาก lab ใหม่
# ใช้: ./test.sh sync | release | migrate | platform | secrets | rollout
set -euo pipefail
cd "$(dirname "$0")"
source env.sh
repo=work/config

step() { printf '\n=== %s\n' "$*"; }
until_ok() { # until_ok วินาที คำสั่ง...
  local limit=$1 start=$SECONDS
  shift
  until "$@" > /dev/null 2>&1; do
    if ((SECONDS - start > limit)); then echo "ไม่สำเร็จใน $limit วินาที: $*"; return 1; fi
    sleep 1
  done
  echo "ใช้ $((SECONDS - start)) วินาที: $*"
}
push() {
  git -C "$repo" add .
  git -C "$repo" commit --quiet --message "$1"
  git -C "$repo" push --quiet 2>&1 | sed '/^remote:/d'
}
policy() { kubectl -n argocd patch application shop-dev --type merge --patch "{\"spec\":{\"syncPolicy\":{\"automated\":$1}}}"; }
image_is() { [[ "$(kubectl -n "$1" get deployment demo -o jsonpath='{.spec.template.spec.containers[0].image}')" == "$2" ]]; }
replicas_is() { [[ "$(kubectl -n dev get deployment demo -o jsonpath='{.spec.replicas}')" == "$1" ]]; }
app_is() { # app_is ชื่อ "Synced Healthy"
  [[ "$(kubectl -n argocd get application "$1" -o jsonpath='{.status.sync.status} {.status.health.status}')" == "$2" ]]
}
condition_has() { kubectl -n argocd get application "$1" -o jsonpath='{.status.conditions[*].message} {.status.operationState.syncResult.resources[*].message}' | grep "$2" > /dev/null; }
gone() { ! kubectl "$@"; }

case "${1:-}" in
  sync)
    ./git-server.sh webhook
    step "sync ด้วยมือ"
    kubectl apply -f "$repo/argocd/shop-dev.yaml"
    until_ok 30 app_is shop-dev "OutOfSync Missing"
    argocd app sync shop-dev > /dev/null
    until_ok 90 app_is shop-dev "Synced Healthy"
    step "แก้ด้วยมือ: automated อย่างเดียวไม่แก้กลับ"
    policy '{}'
    kubectl -n dev scale deployment demo --replicas=3
    sleep 15
    replicas_is 3
    step "selfHeal แก้กลับ"
    policy '{"prune":true,"selfHeal":true}'
    until_ok 30 replicas_is 1
    step "push แล้ว webhook ทำให้ขึ้นเอง และ revert"
    sed -i.bak 's/newTag: .*/newTag: "3" }/' "$repo/shop/dev/kustomization.yaml" && rm "$repo/shop/dev/kustomization.yaml.bak"
    push "dev: demo 3"
    until_ok 20 image_is dev demo:3
    git -C "$repo" revert --no-edit HEAD > /dev/null
    git -C "$repo" push --quiet
    until_ok 20 image_is dev demo:2
    step "ลบของหมดโดยไม่ตั้งใจ ต้องไม่ลบตาม"
    printf 'resources: []\n' > "$repo/shop/dev/kustomization.yaml"
    push "dev: ว่าง"
    until_ok 30 condition_has shop-dev "wipe out all resources"
    kubectl -n dev get deployment demo
    ;;
  release)
    ./git-server.sh webhook
    kubectl apply -f "$repo/argocd/shop-prod.yaml"
    kubectl -n argocd patch application shop-prod --type merge --patch '{"spec":{"syncPolicy":{"automated":{"prune":true,"selfHeal":true}}}}'
    until_ok 90 app_is shop-prod "Synced Healthy"
    ./release.sh prod 3
    sleep 10
    image_is prod demo:1 # ยังไม่ merge ต้องยังไม่เปลี่ยน
    ./release.sh merge 1
    until_ok 30 image_is prod demo:3
    until_ok 90 app_is shop-prod "Synced Healthy"
    ;;
  migrate)
    ./git-server.sh webhook
    ./orders-steps/apply.sh reset
    step "เปลี่ยนชื่อ column ทีเดียว เวอร์ชันเดิมต้องพลาด"
    ./orders-steps/apply.sh rename | tee rename.log
    ! grep -q "พลาด 0 ครั้ง" rename.log
    ./orders-steps/apply.sh reset
    step "แบ่งห้าขั้น ต้องไม่พลาดเลย"
    for s in 1-expand 2-write-both 3-read-new 4-write-new 5-contract; do
      ./orders-steps/apply.sh "$s" | tee step.log
      grep -q "สำเร็จ [1-9][0-9]* ครั้ง พลาด 0 ครั้ง" step.log
    done
    ;;
  platform)
    ./git-server.sh webhook
    cp -R platform "$repo/"
    push "platform"
    step "ไฟล์เดียวได้ครบทุกแอป"
    kubectl apply -f root.yaml
    for a in root orders shop-dev shop-prod; do until_ok 120 app_is "$a" "Synced Healthy"; done
    step "environment ใหม่ที่ยังไม่ได้รับอนุญาต"
    cp -R "$repo/shop/dev" "$repo/shop/staging"
    sed -i.bak 's/: dev$/: staging/' "$repo"/shop/staging/{kustomization,namespace}.yaml && rm "$repo"/shop/staging/*.bak
    push "shop: staging"
    until_ok 240 condition_has shop-staging "do not match any of the allowed destinations"
    step "ขอสิทธิ์ระดับ cluster"
    cat > "$repo/shop/dev/admin.yaml" <<'Y'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata: { name: shop-is-admin }
roleRef: { apiGroup: rbac.authorization.k8s.io, kind: ClusterRole, name: cluster-admin }
subjects: [{ kind: ServiceAccount, name: default, namespace: dev }]
Y
    sed -i.bak 's/^  - namespace.yaml/&\n  - admin.yaml/' "$repo/shop/dev/kustomization.yaml" && rm "$repo/shop/dev/kustomization.yaml.bak"
    push "dev: ขอ cluster-admin"
    until_ok 60 condition_has shop-dev "is not permitted in project shop"
    gone get clusterrolebinding shop-is-admin
    ;;
  secrets)
    ./git-server.sh webhook
    ./addons.sh sealed > /dev/null
    ./addons.sh eso > /dev/null
    ./orders-steps/apply.sh reset
    step "SealedSecret"
    kubectl -n orders create secret generic orders-db --from-literal=password=lab-only --dry-run=client -o yaml \
      | kubeseal -o yaml \
      | kubectl annotate --local -f - argocd.argoproj.io/sync-wave=-2 -o yaml > "$repo/orders/secret.yaml"
    sed -i.bak '/^secretGenerator:/,$d; s/^  - db.yaml/  - secret.yaml\n&/' "$repo/orders/kustomization.yaml" && rm "$repo/orders/kustomization.yaml.bak"
    push "orders: SealedSecret"
    until_ok 60 kubectl -n orders get sealedsecret orders-db
    until_ok 90 app_is orders "Synced Healthy"
    password_is() { [[ "$(kubectl -n orders get secret orders-db -o jsonpath='{.data.password}' | base64 -d)" == "$1" ]]; }
    until_ok 20 password_is lab-only
    step "External Secrets"
    ./eso/put.sh lab-only
    kubectl -n orders create secret generic aws-lab-key --from-literal=id=lab --from-literal=secret=lab
    cp eso/orders-secret.yaml "$repo/orders/secret.yaml"
    push "orders: ExternalSecret"
    until_ok 60 kubectl -n orders get externalsecret orders-db
    until_ok 90 app_is orders "Synced Healthy"
    until_ok 30 password_is lab-only
    step "เปลี่ยนค่าที่ต้นทาง"
    ./eso/put.sh new-password
    until_ok 60 password_is new-password
    ;;
  rollout)
    ./git-server.sh webhook
    ./addons.sh rollouts > /dev/null
    cp -R rollouts/canary rollouts/bluegreen "$repo/"
    push "canary, bluegreen"
    for n in canary bluegreen; do
      sed "s/NAME/$n/g" rollouts/app.yaml | kubectl apply -f -
      until_ok 120 app_is "$n" "Synced Healthy"
    done
    canary() { sed -i.bak "s/newTag: .*/newTag: \"$1\" }/" "$repo/canary/kustomization.yaml" && rm "$repo/canary/kustomization.yaml.bak" && push "canary: demo $1"; }
    stable_is() { [[ "$(kubectl -n canary get rollout web -o jsonpath='{.status.phase} {.status.stableRS}')" == "Healthy $1" ]]; }
    hash() { kubectl -n canary get rollout web -o jsonpath='{.status.currentPodHash}'; }
    step "เวอร์ชันดี ต้องไปจนจบ"
    old=$(hash)
    canary 2
    changed() { [[ "$(hash)" != "$old" ]]; }
    until_ok 30 changed
    until_ok 150 stable_is "$(hash)"
    good=$(hash)
    step "เวอร์ชันที่ตอบ 500 บางส่วน ต้องหยุดเอง"
    canary flaky
    until_ok 150 app_is canary "Synced Degraded"
    kubectl -n canary get analysisruns
    [[ "$(kubectl -n canary get rollout web -o jsonpath='{.status.stableRS}')" == "$good" ]]
    step "blue-green รอคนยืนยัน"
    sed -i.bak 's/image: demo:1/image: demo:2/' "$repo/bluegreen/web.yaml" && rm "$repo/bluegreen/web.yaml.bak"
    push "bluegreen: demo 2"
    until_ok 60 app_is bluegreen "Synced Suspended"
    version() { kubectl -n canary exec deployment/users -- /venv/bin/python -c "import urllib.request as u; print(u.urlopen('http://$1.bluegreen/version').read().decode())"; }
    until_ok 30 bash -c "kubectl -n bluegreen get endpoints web-preview -o jsonpath='{.subsets[*].addresses[*].ip}' | grep -q ."
    version web | grep '"1"'
    version web-preview | grep '"2"'
    kubectl -n bluegreen patch rollout web --subresource status --type merge --patch '{"status":{"pauseConditions":null}}'
    switched() { version web | grep '"2"' > /dev/null; }
    until_ok 30 switched
    ;;
  *)
    sed -n '3p' "$0"
    exit 2
    ;;
esac
