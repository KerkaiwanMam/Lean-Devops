#!/usr/bin/env bash
# ทดสอบ lab Terraform กับ AWS จำลอง ไม่แตะ AWS จริง
# ต้องมี: terraform, AWS CLI และ pip install 'moto[server]==5.2.7'
# ใช้: ./test.sh <static|modules|examples|state|adopt|live|drills>  เปิดหลายชุดพร้อมกันได้
set -euo pipefail
cd "$(dirname "$0")"
suite="${1:?ใช้: static, modules, examples, state, adopt, live หรือ drills}"

EMULATOR_PORT=$(( 20000 + RANDOM % 20000 ))
export EMULATOR_PORT
# shellcheck source=labs/terraform/env.sh
source env.sh
export TF_IN_AUTOMATION=true TF_INPUT=false TF_CLI_ARGS="-no-color"
tmp="$(mktemp -d)"
server=""
trap 'if [[ -n "$server" ]]; then kill "$server"; fi; rm -rf "$tmp"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
emulator() {
  MOTO_IAM_LOAD_MANAGED_POLICIES=true HTTP_PROXY="" moto_server -p "$EMULATOR_PORT" > "$tmp/emulator.log" 2>&1 &
  server=$!
  for _ in $(seq 60); do curl --silent --output /dev/null "$AWS_ENDPOINT_URL/moto-api/" && return; sleep 0.5; done
  fail "AWS จำลองไม่ขึ้น"
}
# ทำงานในสำเนา ไฟล์ใน repo จะได้ไม่เปลี่ยน
work() { mkdir -p "$tmp/$1"; cp -R "$1/." "$tmp/$1/"; cd "$tmp/$1"; terraform init -lockfile=readonly > /dev/null; }
plan() { terraform plan -out=check.tfplan "$@" > plan.log || { cat plan.log; fail "plan ไม่ผ่าน"; }; }
# สรุป plan เช่น "create=1 delete=1"  ว่าง = ไม่มีอะไรเปลี่ยน
summary() {
  terraform show -json check.tfplan | python3 -c '
import collections, json, sys
count = collections.Counter(a for c in json.load(sys.stdin).get("resource_changes", [])
                            if c["mode"] == "managed" for a in c["change"]["actions"] if a != "no-op")
print(*(f"{name}={n}" for name, n in sorted(count.items())))'
}
expect() { local got; got="$(summary)"; [[ "$got" == "$1" ]] || { cat plan.log; fail "ต้องได้ [$1] แต่ได้ [$got]"; }; }
apply() { terraform apply -auto-approve > apply.log 2>&1 || { cat apply.log; fail "apply ไม่ผ่าน"; }; }

# module ไม่มี lock file ของตัวเอง ยืมของ live มาใช้ตอนทดสอบ
for dir in modules/*; do [[ -f "$dir/.terraform.lock.hcl" ]] || cp live/dev/.terraform.lock.hcl "$dir/"; done

case "$suite" in
  static)
    terraform fmt -check -recursive .
    for dir in examples/* live/* modules/*; do
      (
        cd "$dir"
        terraform init -backend=false > /dev/null
        terraform validate > /dev/null
      ) || fail "$dir"
      echo "ok: $dir"
    done
    ;;
  modules)
    for dir in modules/*; do (cd "$dir"; terraform init -backend=false > /dev/null; terraform test); done
    ;;
  examples)
    emulator
    root="$PWD"
    work examples/first
    plan; expect "create=1"; apply
    sed -i.bak 's/lean-devops-notes/lean-devops-notes-2/' main.tf
    plan; expect "create=1 delete=1"
    terraform destroy -auto-approve > /dev/null
    echo "ok: first"

    cd "$root"; work examples/language
    apply; plan; expect ""
    plan -var='subnets={"only"={number=1,zone=0}}'; [[ "$(summary)" == *delete* ]] || fail "ลด subnet แล้วต้องมีการลบ"
    if terraform plan -var=environment=test > bad.log 2>&1; then fail "environment ผิดต้องไม่ผ่าน"; fi
    grep --quiet "dev หรือ prod" bad.log || fail "ข้อความ validation"
    echo "ok: language"

    cd "$root"; work examples/change
    sed -i.bak '/^resource "aws_db_instance"/,/^}/d' main.tf # database จำลองช้า
    apply
    group="$(aws ec2 describe-security-groups --filters Name=group-name,Values=web --query 'SecurityGroups[0].GroupId' --output text)"
    aws ec2 authorize-security-group-ingress --group-id "$group" --protocol tcp --port 22 --cidr 0.0.0.0/0 > /dev/null
    plan; expect "" # กฎที่เพิ่มด้วยมือไม่ขึ้นใน plan ปกติ
    terraform plan -refresh-only > refresh.log
    grep --quiet "changed outside of Terraform" refresh.log || fail "refresh-only ต้องเห็น"
    cat >> main.tf << 'HCL'
resource "aws_vpc_security_group_rules_exclusive" "web" {
  security_group_id = aws_security_group.web.id
  ingress_rule_ids  = [aws_vpc_security_group_ingress_rule.http.id]
  egress_rule_ids   = []
}
HCL
    apply
    [[ "$(aws ec2 describe-security-groups --group-ids "$group" --query 'SecurityGroups[0].IpPermissions[].FromPort' --output text)" == 80 ]] || fail "port 22 ต้องถูกปิด"
    echo "ok: change"
    ;;
  state)
    emulator
    aws s3 mb s3://lean-devops-tfstate > /dev/null
    aws s3api put-bucket-versioning --bucket lean-devops-tfstate --versioning-configuration Status=Enabled
    export TF_VAR_db_password=secret-stored TF_VAR_db_password_ephemeral=secret-not-stored
    work examples/state
    apply
    terraform state pull > state.json
    grep --quiet secret-stored state.json || fail "ค่า sensitive ต้องอยู่ใน state"
    if grep --quiet secret-not-stored state.json; then fail "ค่า write-only ต้องไม่อยู่ใน state"; fi
    [[ "$(aws ssm get-parameter --name /demo/not-stored --with-decryption --query Parameter.Value --output text)" == secret-not-stored ]] || fail "ค่าต้องถึง AWS"
    terraform apply -auto-approve -var=slow=8 > slow.log 2>&1 &
    slow=$!
    for _ in $(seq 40); do aws s3 ls s3://lean-devops-tfstate/examples/state.tfstate.tflock > /dev/null && break; sleep 0.2; done
    if terraform plan > locked.log 2>&1; then fail "คนที่สองต้องติด lock"; fi
    grep --quiet "Error acquiring the state lock" locked.log || { cat locked.log; fail "ข้อความ lock"; }
    wait "$slow"
    [[ "$(aws s3api list-object-versions --bucket lean-devops-tfstate --prefix examples/state.tfstate --query 'length(Versions)')" -ge 2 ]] || fail "ต้องมี state หลายเวอร์ชัน"
    echo "ok: state"
    ;;
  adopt)
    emulator
    (cd ../aws; MY_IP=203.0.113.7 IAM_WAIT=0 ./up.sh --yes > "$tmp/up.log")
    work examples/adopt
    [[ "$(terraform query | grep --count '^list\.')" == 6 ]] || fail "query ต้องเจอ 6 รายการ"
    plan; expect ""
    grep --quiet "7 to import, 0 to add, 0 to change, 0 to destroy" plan.log || { cat plan.log; fail "import"; }
    apply
    rm imports.tf
    plan; expect ""
    echo "ok: adopt"
    ;;
  live)
    emulator
    aws s3 mb s3://lean-devops-tfstate > /dev/null
    cp -R ../aws "$tmp/aws"
    mkdir "$tmp/terraform"
    cp -R modules live "$tmp/terraform/"
    create() (
      cd "$tmp/terraform/live/$1"
      terraform init -lockfile=readonly > /dev/null
      plan; expect "create=30"
      terraform show -json check.tfplan | "$OLDPWD/ci/guard.py" > /dev/null || fail "guard ต้องยอมให้สร้าง"
      apply
      group="lean-devops-$1"
      [[ "$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$group" --query 'AutoScalingGroups[0].[MinSize,MaxSize]' --output text | tr '\t' -)" == "$2" ]] || fail "$1: ขนาดกลุ่ม"
      plan -destroy
      if terraform show -json check.tfplan | "$OLDPWD/ci/guard.py" > /dev/null; then fail "guard ต้องหยุดการลบ"; fi
      terraform destroy -auto-approve > /dev/null
      echo "ok: $1"
    )
    create dev 1-2 &
    dev=$!
    create prod 2-4 &
    prod=$!
    wait "$dev" && wait "$prod"
    [[ "$(aws ec2 describe-vpcs --filters Name=tag:Project,Values=lean-devops --query 'length(Vpcs)')" == 0 ]] || fail "ยังมี VPC เหลือ"
    ;;
  drills)
    emulator
    (cd live/dev; terraform init -backend=false > /dev/null) # เก็บ provider ไว้ใน cache ก่อนเปิดพร้อมกัน
    drills/all.sh
    ;;
  *) fail "ไม่รู้จักชุด $suite" ;;
esac
