#!/usr/bin/env bash
# ทดสอบ script ทั้งชุดกับ AWS จำลอง (moto) ไม่แตะ AWS จริง และไม่มีค่าใช้จ่าย
# ต้องมี: pip install 'moto[server]' และ AWS CLI
# ข้อจำกัด: พิสูจน์ว่าเรียก API ถูกและคืนสภาพได้ ไม่ได้พิสูจน์ว่า network หรือแอปทำงานจริง
set -euo pipefail
cd "$(dirname "$0")/.."

export AWS_ENDPOINT_URL=http://127.0.0.1:5555 AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_REGION=ap-southeast-1 AWS_DEFAULT_REGION=ap-southeast-1 AWS_PAGER="" NO_PROXY=127.0.0.1 no_proxy=127.0.0.1 MY_IP=203.0.113.7
unset AWS_PROFILE AWS_SESSION_TOKEN

MOTO_IAM_LOAD_MANAGED_POLICIES=true moto_server -p 5555 > /dev/null 2>&1 &
server=$!
trap 'kill $server' EXIT
for _ in $(seq 40); do curl --silent --output /dev/null "$AWS_ENDPOINT_URL/moto-api/" && break; sleep 0.5; done

fail() { echo "FAIL: $*" >&2; exit 1; }
q() { aws "$@" --output json; }
snapshot() { python3 test/snapshot.py; } # สภาพ network ทั้งหมด ใช้เทียบก่อนพังกับหลังซ่อม

vpcs_before="$(q ec2 describe-vpcs --query 'length(Vpcs)')"
volumes_before="$(q ec2 describe-volumes --query 'length(Volumes)')"

./up.sh --yes > /dev/null
[[ "$(q ec2 describe-security-groups --filters Name=tag:Project,Values=lean-devops-lab \
  --query 'SecurityGroups[].IpPermissions[].[FromPort,ToPort,IpRanges[0].CidrIp][]' | tr -d ' \n')" == '[80,80,"203.0.113.7/32"]' ]] \
  || fail "security group ต้องเปิดแค่ port 80 ให้ IP เดียว"
if ./up.sh --yes > /dev/null 2>&1; then fail "up.sh รันซ้ำต้องหยุด"; fi
echo "ok: สร้าง"

good="$(snapshot)"
for n in 1 2 3 4 5 6 7 8; do
  ./fault.sh break "$n" > /dev/null
  case "$n" in
    5 | 6 | 8) ;; # เปลี่ยนในเครื่องหรือแค่ที่อยู่ AWS จำลองมองไม่เห็น
    *) [[ "$(snapshot)" != "$good" ]] || fail "ข้อ $n ไม่ได้ทำให้อะไรเปลี่ยน" ;;
  esac
  ./fault.sh fix > /dev/null
  [[ "$(snapshot)" == "$good" ]] || fail "ข้อ $n ซ่อมแล้วไม่เหมือนเดิม"
done
[[ "$(q ssm list-commands --query 'length(Commands)')" == 4 ]] || fail "ข้อ 5 และ 6 ต้องสั่งงานในเครื่อง"
echo "ok: พังและซ่อมครบ 8 ข้อ"

./down.sh > /dev/null
[[ "$(q ec2 describe-vpcs --query 'length(Vpcs)')" == "$vpcs_before" ]] || fail "เหลือ VPC"
[[ "$(q ec2 describe-volumes --query 'length(Volumes)')" == "$volumes_before" ]] || fail "เหลือ disk"
[[ "$(q iam list-roles --query "length(Roles[?RoleName=='lean-devops-lab-ec2'])")" == 0 ]] || fail "เหลือ IAM role"
./down.sh > /dev/null || fail "down.sh รันซ้ำต้องไม่พัง"
echo "ok: ลบหมด"
