# shellcheck shell=bash
# ส่วนที่ทุก script ใช้ร่วมกัน
set -euo pipefail

export AWS_REGION="${AWS_REGION:-ap-southeast-1}" # สิงคโปร์
export AWS_DEFAULT_REGION="$AWS_REGION" AWS_PAGER=""
PROJECT=lean-devops-lab # ทุกอย่างติด tag นี้ และลบเฉพาะที่มี tag นี้
# shellcheck disable=SC2034 # ใช้ใน up.sh และ down.sh
ROLE="$PROJECT-ec2"

die() { echo "ผิดพลาด: $*" >&2; exit 1; }
command -v aws > /dev/null || die "ยังไม่ได้ติดตั้ง AWS CLI"

# หา ID จาก tag  ใช้: find_id <describe-...> <JMESPath ที่ได้รายการ ID>
find_id() {
  aws ec2 "$1" --filters "Name=tag:Project,Values=$PROJECT" "${@:3}" --query "$2" --output text | tr '\t' '\n' | sed '/^None$/d;/^$/d'
}
vpc_id() { find_id describe-vpcs 'Vpcs[].VpcId'; }
instance_id() {
  find_id describe-instances 'Reservations[].Instances[].InstanceId' "Name=instance-state-name,Values=pending,running,stopping,stopped"
}
public_ip() { aws ec2 describe-instances --instance-ids "$1" --query 'Reservations[0].Instances[0].PublicIpAddress' --output text; }
sg_id() { find_id describe-security-groups 'SecurityGroups[].GroupId'; }

# รันคำสั่ง โดยยอมรับ error ที่ระบุ เช่น "มีอยู่แล้ว"  ใช้: allow <รูปแบบ error> คำสั่ง...
allow() {
  local pattern="$1" output; shift
  if ! output="$("$@" 2>&1)"; then
    grep --quiet --extended-regexp "$pattern" <<< "$output" || { echo "$output" >&2; return 1; }
  fi
}
