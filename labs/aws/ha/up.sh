#!/usr/bin/env bash
# สร้างแอปหลายเครื่องหลัง load balancer  ใช้: ./up.sh [--yes]
# มีค่าใช้จ่าย: ALB, EC2 2-4 เครื่อง, disk และ public IPv4  ลบด้วย ./down.sh ทันทีที่เลิกเรียน
cd "$(dirname "$0")" || exit 1
source ./common.sh

account="$(aws sts get-caller-identity --query Account --output text)" || die "ยังไม่ได้ login ลอง: aws login"
[[ -z "$(vpc_id)" ]] || die "มี lab นี้อยู่แล้วใน $AWS_REGION รัน ./down.sh ก่อน"
my_ip="$(find_my_ip)"
echo "บัญชี $account  region $AWS_REGION  เปิดเว็บให้เฉพาะ $my_ip"
echo "lab นี้มีราคาสูงกว่า lab EC2 เพราะมี ALB และหลายเครื่อง"
if [[ "${1:-}" != --yes ]]; then
  read -r -p "สร้างเลยไหม (พิมพ์ yes) " answer
  [[ "$answer" == yes ]] || die "ยกเลิก"
fi
trap 'echo "สร้างไม่สำเร็จ รัน ./down.sh เพื่อลบส่วนที่สร้างไปแล้ว" >&2' ERR

echo "1/5 network สอง AZ"
create_network

echo "2/5 security group: เรา → load balancer → แอป"
security_group() { # security_group <ชื่อ>
  aws ec2 create-security-group --vpc-id "$vpc" --group-name "$PROJECT-$1" --description "$1" \
    --tag-specifications "$(tags security-group "$1")" --query GroupId --output text
}
sg_lb="$(security_group lb)"
sg_app="$(security_group app)"
aws ec2 authorize-security-group-ingress --group-id "$sg_lb" --protocol tcp --port 80 --cidr "$my_ip/32" > /dev/null
aws ec2 authorize-security-group-ingress --group-id "$sg_app" --protocol tcp --port 80 --source-group "$sg_lb" > /dev/null

echo "3/5 load balancer"
target="$(aws elbv2 create-target-group --name "$PROJECT" --protocol HTTP --port 80 --vpc-id "$vpc" \
  --health-check-path /healthz --health-check-interval-seconds 10 --health-check-timeout-seconds 3 \
  --healthy-threshold-count 2 --unhealthy-threshold-count 2 \
  --query 'TargetGroups[0].TargetGroupArn' --output text)"
aws elbv2 modify-target-group-attributes --target-group-arn "$target" \
  --attributes Key=deregistration_delay.timeout_seconds,Value=30 > /dev/null
read -r lb_arn lb_dns <<< "$(aws elbv2 create-load-balancer --name "$PROJECT" --type application \
  --subnets "$public_a" "$public_b" --security-groups "$sg_lb" --tags "Key=Project,Value=$PROJECT" \
  --query 'LoadBalancers[0].[LoadBalancerArn,DNSName]' --output text)"
aws elbv2 create-listener --load-balancer-arn "$lb_arn" --protocol HTTP --port 80 \
  --default-actions "Type=forward,TargetGroupArn=$target" > /dev/null

echo "4/5 launch template"
create_ec2_role ../iam/ec2-trust.json
sleep "${IAM_WAIT:-15}" # IAM ใช้เวลากระจาย role ใหม่
aws ec2 create-launch-template --launch-template-name "$PROJECT" \
  --launch-template-data "$(launch_template_data v1 "$(latest_ami)" "$sg_app")" > /dev/null

echo "5/5 Auto Scaling group: 2 ถึง 4 เครื่อง"
aws autoscaling create-auto-scaling-group --auto-scaling-group-name "$PROJECT" \
  --launch-template "LaunchTemplateName=$PROJECT,Version=\$Latest" \
  --min-size 2 --max-size 4 --desired-capacity 2 --vpc-zone-identifier "$public_a,$public_b" \
  --target-group-arns "$target" --health-check-type ELB --health-check-grace-period 420 \
  --default-instance-warmup 300 --tags "Key=Project,Value=$PROJECT,PropagateAtLaunch=true"
aws autoscaling put-scaling-policy --auto-scaling-group-name "$PROJECT" --policy-name cpu-50 \
  --policy-type TargetTrackingScaling --target-tracking-configuration \
  '{"PredefinedMetricSpecification":{"PredefinedMetricType":"ASGAverageCPUUtilization"},"TargetValue":50}' > /dev/null

cat <<MSG

สร้างแล้ว รอราว 5 นาทีจนทั้งสองเครื่องเป็น healthy ดูด้วย ./status.sh แล้ว
  curl http://$lb_dns/version
เลิกเรียนแล้วลบ: ./down.sh
MSG
