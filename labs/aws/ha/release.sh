#!/usr/bin/env bash
# ปล่อยเวอร์ชันใหม่โดยสร้างเครื่องใหม่ก่อน แล้วค่อยปิดเครื่องเก่า  ใช้: ./release.sh v2
cd "$(dirname "$0")" || exit 1
source ./common.sh

release="${1:-}"
[[ "$release" =~ ^[a-zA-Z0-9.]{1,20}$ ]] || die "ใช้: ./release.sh v2"
group="$(find_id describe-security-groups 'SecurityGroups[].GroupId' "Name=tag:Name,Values=$PROJECT-app")"
[[ -n "$group" ]] || die "ยังไม่มี lab รัน ./up.sh ก่อน"

aws ec2 create-launch-template-version --launch-template-name "$PROJECT" \
  --launch-template-data "$(launch_template_data "$release" "$(latest_ami)" "$group")" > /dev/null
# InstanceWarmup ต้องนานกว่าเวลาที่เครื่องติดตั้งตัวเอง ไม่งั้นเครื่องเก่าถูกปิดก่อนเครื่องใหม่พร้อม
aws autoscaling start-instance-refresh --auto-scaling-group-name "$PROJECT" \
  --preferences '{"MinHealthyPercentage":100,"MaxHealthyPercentage":200,"InstanceWarmup":420}' \
  --query InstanceRefreshId --output text
echo "ดูความคืบหน้า:"
echo "  aws autoscaling describe-instance-refreshes --region $AWS_REGION --auto-scaling-group-name $PROJECT --query 'InstanceRefreshes[0].[Status,PercentageComplete]'"
