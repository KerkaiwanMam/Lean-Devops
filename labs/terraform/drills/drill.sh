#!/usr/bin/env bash
# โจทย์ซ่อม Terraform บน AWS จำลอง  ต้อง ../emulator.sh start และ source ../env.sh ก่อน
# ใช้: ./drill.sh start 3    เปิดโจทย์ แล้วแก้ไฟล์ work/3/main.tf
#      ./drill.sh check 3    ตรวจว่าซ่อมสำเร็จไหม
#      ./drill.sh solve 3    ใช้เฉลย
#      ./drill.sh clean 3    ลบทิ้ง
set -euo pipefail
cd "$(dirname "$0")"
root="$PWD"

[[ $# -eq 2 && -d "$root/$2" ]] || { sed -n '3,6p' "$0"; exit 2; }
# กันพลาดไปทำกับบัญชีจริง
[[ "${AWS_ENDPOINT_URL:-}" == http://127.0.0.1:* ]] || { echo "ยังไม่ได้ source ../env.sh"; exit 1; }
n="$2" work="$root/work/$2"

tf() { terraform -chdir="$work" "$@"; }
fail() { echo "ข้อ $n: ยังไม่ผ่าน: $*"; exit 1; }
apply() { tf apply -auto-approve -input=false -no-color > "$work/log" 2>&1; }
# นับจำนวนที่จะทำ  ใช้: actions delete
actions() {
  tf plan -input=false -out=check.tfplan > "$work/log" 2>&1 || fail "plan ไม่ผ่าน ดู $work/log"
  tf show -json check.tfplan | python3 -c '
import json, sys
changes = json.load(sys.stdin).get("resource_changes", [])
print(sum(sys.argv[1] in c["change"]["actions"] for c in changes))' "$1"
}
must_apply() { apply || fail "apply ไม่ผ่าน ดู $work/log"; }

case "$1" in
  start)
    [[ ! -d "$work" ]] || { echo "มีอยู่แล้ว รัน clean $n ก่อน"; exit 1; }
    mkdir -p "$work"
    cp ../live/dev/.terraform.lock.hcl "$work/"
    if [[ "$n" == 10 ]]; then aws s3 mb s3://lean-devops-drill > /dev/null 2>&1 || true; fi
    cp "$n/broken.tf" "$work/main.tf"
    tf init -input=false > /dev/null
    # บางข้อเริ่มจากของที่มีอยู่แล้ว
    if [[ -f "$n/before.tf" ]]; then
      cp "$n/before.tf" "$work/main.tf"
      must_apply
      cp "$n/broken.tf" "$work/main.tf"
    fi
    case "$n" in
      7)
        aws iam create-role --role-name drill-app --query Role.RoleId --output text \
          --assume-role-policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":"sts:AssumeRole","Principal":{"Service":"ec2.amazonaws.com"}}]}' > "$work/role-id"
        ;;
      8)
        group="$(aws ec2 describe-security-groups --filters Name=group-name,Values=drill-web --query 'SecurityGroups[0].GroupId' --output text)"
        aws ec2 authorize-security-group-ingress --group-id "$group" --protocol tcp --port 22 --cidr 0.0.0.0/0 > /dev/null
        ;;
      10)
        printf '{"ID":"11111111-2222-3333-4444-555555555555","Operation":"OperationTypeApply","Info":"","Who":"ci@runner-that-died","Version":"1.17.3","Created":"2027-01-01T03:00:00Z","Path":"lean-devops-drill/drill-10.tfstate"}' \
          | aws s3 cp - s3://lean-devops-drill/drill-10.tfstate.tflock > /dev/null
        ;;
    esac
    echo "แก้ไฟล์ $work/main.tf แล้วลอง: terraform -chdir=$work plan"
    ;;
  check)
    case "$n" in
      2) [[ "$(actions delete)" == 0 ]] || fail "subnet เดิมยังจะถูกลบ" ;;
      3)
        [[ "$(actions delete)" == 1 && "$(actions update)" == 0 && "$(actions create)" == 0 ]] || fail "ต้องลบแค่ alice คนเดียว และไม่แตะคนอื่น" ;;
    esac
    must_apply
    case "$n" in
      6) [[ "$(actions update)" == 0 ]] || fail "plan ครั้งที่สองยังมีการเปลี่ยนแปลง" ;;
      7) [[ "$(aws iam get-role --role-name drill-app --query Role.RoleId --output text)" == "$(< "$work/role-id")" ]] || fail "role เดิมถูกลบไปแล้ว" ;;
      8)
        ports="$(aws ec2 describe-security-groups --filters Name=group-name,Values=drill-web --query 'SecurityGroups[0].IpPermissions[].FromPort' --output text)"
        [[ "$ports" == 80 ]] || fail "port ที่เปิดอยู่: $ports" ;;
      9)
        if grep --quiet not-a-real-key "$work/terraform.tfstate"; then fail "ยังเห็นความลับใน state"; fi
        [[ "$(aws ssm get-parameter --name /drill/api-key --with-decryption --query Parameter.Value --output text)" == not-a-real-key-123 ]] || fail "แอปอ่านค่าไม่ได้" ;;
    esac
    echo "ข้อ $n: ผ่าน"
    ;;
  solve)
    cp "$n/fixed.tf" "$work/main.tf"
    [[ "$n" != 10 ]] || tf force-unlock -force 11111111-2222-3333-4444-555555555555
    ;;
  clean)
    if [[ "$n" == 10 ]]; then tf force-unlock -force 11111111-2222-3333-4444-555555555555 > /dev/null 2>&1 || true; fi
    if [[ "$n" == 7 ]]; then aws iam delete-role --role-name drill-app > /dev/null 2>&1 || true; fi
    cp "$n/fixed.tf" "$work/main.tf"
    sed -i.bak '/^import {/,/^}/d' "$work/main.tf"
    tf destroy -auto-approve -input=false > /dev/null
    rm -rf "$work"
    ;;
  *) sed -n '3,6p' "$0"; exit 2 ;;
esac
