# shellcheck shell=bash
# ส่วนที่ทุก script ใช้ร่วมกัน
set -euo pipefail

export AWS_REGION="${AWS_REGION:-ap-southeast-1}" # สิงคโปร์
export AWS_DEFAULT_REGION="$AWS_REGION" AWS_PAGER=""
PROJECT="${PROJECT:-lean-devops-lab}" # ทุกอย่างติด tag นี้ และลบเฉพาะที่มี tag นี้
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

find_my_ip() {
  local ip="${MY_IP:-$(curl --fail --silent https://checkip.amazonaws.com)}"
  [[ "$ip" =~ ^[0-9]+(\.[0-9]+){3}$ ]] || die "หา IP ของเราไม่ได้ ตั้งเองด้วย MY_IP=1.2.3.4"
  echo "$ip"
}
latest_ami() {
  aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
    --query Parameter.Value --output text
}

SSM_POLICY=arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore # ให้ใช้ Session Manager ได้
create_ec2_role() { # create_ec2_role <ไฟล์ trust policy>
  aws iam create-role --role-name "$ROLE" --tags "Key=Project,Value=$PROJECT" --assume-role-policy-document "file://$1" > /dev/null
  aws iam attach-role-policy --role-name "$ROLE" --policy-arn "$SSM_POLICY"
  aws iam create-instance-profile --instance-profile-name "$ROLE" > /dev/null
  aws iam add-role-to-instance-profile --instance-profile-name "$ROLE" --role-name "$ROLE"
}
delete_ec2_role() {
  allow NoSuchEntity aws iam remove-role-from-instance-profile --instance-profile-name "$ROLE" --role-name "$ROLE"
  allow NoSuchEntity aws iam delete-instance-profile --instance-profile-name "$ROLE"
  allow NoSuchEntity aws iam detach-role-policy --role-name "$ROLE" --policy-arn "$SSM_POLICY"
  allow NoSuchEntity aws iam delete-role --role-name "$ROLE"
}
