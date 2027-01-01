#!/usr/bin/env bash
# ทดสอบ script ทั้งชุดกับ AWS จำลอง (moto) ไม่แตะ AWS จริง และไม่มีค่าใช้จ่าย
# ต้องมี: pip install 'moto[server]' และ AWS CLI
# ใช้: emulator-test.sh <ec2|ha|s3> [เลขข้อที่จะลองพัง...]  รันหลายชุดพร้อมกันได้
# ข้อจำกัด: พิสูจน์ว่าเรียก API ถูกและคืนสภาพได้ ไม่ได้พิสูจน์ว่า network หรือแอปทำงานจริง
set -euo pipefail
cd "$(dirname "$0")/.."

suite="${1:?ใช้: ec2, ha หรือ s3}"; shift
port=$(( 20000 + RANDOM % 20000 ))
FAULT_FILE="$(mktemp --dry-run)"
export FAULT_FILE AWS_ENDPOINT_URL=http://127.0.0.1:$port AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_REGION=ap-southeast-1 AWS_DEFAULT_REGION=ap-southeast-1 AWS_PAGER="" NO_PROXY=127.0.0.1 no_proxy=127.0.0.1 MY_IP=203.0.113.7 IAM_WAIT=0
unset AWS_PROFILE AWS_SESSION_TOKEN

MOTO_IAM_LOAD_MANAGED_POLICIES=true moto_server -p "$port" > /dev/null 2>&1 &
server=$!
trap 'kill $server' EXIT
for _ in $(seq 40); do curl --silent --output /dev/null "$AWS_ENDPOINT_URL/moto-api/" && break; sleep 0.5; done

fail() { echo "FAIL: $*" >&2; exit 1; }
q() { aws "$@" --output json; }
snapshot() { python3 test/snapshot.py; } # สภาพ network ทั้งหมด ใช้เทียบก่อนพังกับหลังซ่อม

vpcs_before="$(q ec2 describe-vpcs --query 'length(Vpcs)')"
volumes_before="$(q ec2 describe-volumes --query 'length(Volumes)')"

case "$suite" in
  ec2)
    dir=. PROJECT_NAME=lean-devops-lab
    ./up.sh --yes > /dev/null
    [[ "$(q ec2 describe-security-groups --filters Name=tag:Project,Values=lean-devops-lab \
      --query 'SecurityGroups[].IpPermissions[].[FromPort,ToPort,IpRanges[0].CidrIp][]' | tr -d ' \n')" == '[80,80,"203.0.113.7/32"]' ]] \
      || fail "security group ต้องเปิดแค่ port 80 ให้ IP เดียว"
    if ./up.sh --yes > /dev/null 2>&1; then fail "up.sh รันซ้ำต้องหยุด"; fi
    echo "ok: สร้าง"

    good="$(snapshot)"
    in_machine=0
    for n in "$@"; do
      ./fault.sh break "$n" > /dev/null
      case "$n" in
        5 | 6) in_machine=$(( in_machine + 2 )) ;; # สั่งในเครื่องทั้งตอนพังและตอนซ่อม
        8) ;; # เปลี่ยนแค่ที่อยู่
        *) [[ "$(snapshot)" != "$good" ]] || fail "ข้อ $n ไม่ได้ทำให้อะไรเปลี่ยน" ;;
      esac
      ./fault.sh fix > /dev/null
      [[ "$(snapshot)" == "$good" ]] || fail "ข้อ $n ซ่อมแล้วไม่เหมือนเดิม"
    done
    [[ "$(q ssm list-commands --query 'length(Commands)')" == "$in_machine" ]] || fail "ข้อ 5 และ 6 ต้องสั่งงานในเครื่อง"
    echo "ok: พังและซ่อมข้อ $*"
    ;;
  ha)
    dir=ha PROJECT_NAME=lean-devops-ha
    ha/up.sh --yes > /dev/null
    group() { aws autoscaling describe-auto-scaling-groups --query "AutoScalingGroups[0].$1" --output text; }
    [[ "$(group 'length(Instances)')" == 2 ]] || fail "ต้องมี 2 เครื่อง"
    # AWS จำลองวางทุกเครื่องใน AZ เดียว จึงตรวจจาก subnet ที่กลุ่มได้รับ
    IFS=, read -r -a subnets <<< "$(group VPCZoneIdentifier)"
    [[ "$(aws ec2 describe-subnets --subnet-ids "${subnets[@]}" --query 'Subnets[].AvailabilityZone' --output text | tr '\t' '\n' | sort -u | wc -l)" == 2 ]] || fail "ต้องอยู่คนละ AZ"
    [[ "$(aws elbv2 describe-target-health --target-group-arn "$(group 'TargetGroupARNs[0]')" --query 'length(TargetHealthDescriptions)')" == 2 ]] || fail "เครื่องไม่ได้เข้า target group"
    rules="$(q ec2 describe-security-groups --filters Name=tag:Name,Values=lean-devops-ha-app --query 'SecurityGroups[0].IpPermissions[]')"
    [[ "$rules" == *'"GroupId": "sg-'* && "$rules" != *CidrIp* ]] || fail "แอปต้องรับจาก load balancer เท่านั้น"
    ha/status.sh > /dev/null
    echo "ok: สร้าง"
    # shellcheck disable=SC2016 # $Latest เป็นคำของ AWS
    user_data() { aws ec2 describe-launch-template-versions --launch-template-name lean-devops-ha --versions '$Latest' --query 'LaunchTemplateVersions[0].LaunchTemplateData.UserData' --output text | base64 -d; }
    [[ "$(user_data)" == "$(cat user-data.sh)" ]] || fail "user data ไม่ตรงกับไฟล์"
    # AWS จำลองไม่มี instance refresh จึงยอมให้ขั้นสุดท้ายล้มได้ และตรวจแค่ launch template
    ha/release.sh v2 > /dev/null 2> "$FAULT_FILE" || grep --quiet "Internal Server Error" "$FAULT_FILE" || { cat "$FAULT_FILE"; fail "release.sh"; }
    rm -f "$FAULT_FILE"
    grep --quiet '^RELEASE=v2$' <<< "$(user_data)" || fail "เวอร์ชันใหม่ไม่ได้เข้า launch template"
    echo "ok: เตรียมเวอร์ชันใหม่"
    ;;
  s3)
    bucket="$(s3/up.sh)"
    [[ "$(aws s3api get-public-access-block --bucket "$bucket" --query 'PublicAccessBlockConfiguration.*' --output text | tr -d '\t')" == TrueTrueTrueTrue ]] || fail "ต้องปิดสาธารณะ"
    [[ "$(aws s3api get-bucket-lifecycle-configuration --bucket "$bucket" --query 'length(Rules)')" == 2 ]] || fail "lifecycle"
    [[ "$(aws s3api get-bucket-policy --bucket "$bucket" --query Policy --output text)" == *"$bucket/*"* ]] || fail "policy"
    echo "ok: สร้าง"
    aws s3api delete-bucket-policy --bucket "$bucket" # AWS จำลองไม่ใช่ HTTPS นโยบายจึงห้ามทุกอย่าง
    echo v1 | aws s3 cp - "s3://$bucket/report.txt"
    echo v2 | aws s3 cp - "s3://$bucket/report.txt"
    aws s3 rm "s3://$bucket/report.txt" > /dev/null
    if aws s3 cp "s3://$bucket/report.txt" - > /dev/null 2>&1; then fail "ลบแล้วต้องอ่านไม่ได้"; fi
    marker="$(aws s3api list-object-versions --bucket "$bucket" --prefix report.txt --query 'DeleteMarkers[?IsLatest].VersionId' --output text)"
    aws s3api delete-object --bucket "$bucket" --key report.txt --version-id "$marker" > /dev/null
    [[ "$(aws s3 cp "s3://$bucket/report.txt" -)" == v2 ]] || fail "กู้ไฟล์ที่ลบไม่ได้"
    oldest="$(aws s3api list-object-versions --bucket "$bucket" --prefix report.txt --query 'Versions[-1].VersionId' --output text)"
    aws s3api copy-object --bucket "$bucket" --key report.txt --copy-source "$bucket/report.txt?versionId=$oldest" > /dev/null
    [[ "$(aws s3 cp "s3://$bucket/report.txt" -)" == v1 ]] || fail "ย้อนเวอร์ชันไม่ได้"
    [[ "$(curl --silent "$(aws s3 presign "s3://$bucket/report.txt" --expires-in 60)")" == v1 ]] || fail "presigned URL"
    echo "ok: กู้ไฟล์ ย้อนเวอร์ชัน และ presigned URL"
    s3/down.sh --yes > /dev/null
    [[ "$(aws s3api list-buckets --query 'length(Buckets)')" == 0 ]] || fail "เหลือ bucket"
    s3/down.sh --yes > /dev/null || fail "down.sh รันซ้ำต้องไม่พัง"
    echo "ok: ลบหมด"
    exit
    ;;
  *) fail "ไม่รู้จัก $suite" ;;
esac

"$dir/down.sh" > /dev/null
[[ "$(q ec2 describe-vpcs --query 'length(Vpcs)')" == "$vpcs_before" ]] || fail "เหลือ VPC"
[[ "$(q ec2 describe-volumes --query 'length(Volumes)')" == "$volumes_before" ]] || fail "เหลือ disk"
[[ "$(q iam list-roles --query "length(Roles[?RoleName=='$PROJECT_NAME-ec2'])")" == 0 ]] || fail "เหลือ IAM role"
"$dir/down.sh" > /dev/null || fail "down.sh รันซ้ำต้องไม่พัง"
echo "ok: ลบหมด"
