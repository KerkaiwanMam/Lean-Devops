#!/usr/bin/env bash
# ลบทุกอย่างที่ up.sh สร้าง รันซ้ำได้  ใช้: ./down.sh
cd "$(dirname "$0")" || exit 1
source ./common.sh

# ต้องลบกลุ่มก่อน ถ้าลบแค่เครื่อง กลุ่มจะสร้างเครื่องใหม่มาแทน
mapfile -t instances < <(instance_id)
echo "ลบ Auto Scaling group และ EC2"
allow "not found|does not exist|ValidationError" aws autoscaling delete-auto-scaling-group --auto-scaling-group-name "$PROJECT" --force-delete
for _ in $(seq 60); do
  left="$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$PROJECT" --query 'length(AutoScalingGroups)' --output text)"
  [[ "$left" != 0 ]] || break
  sleep 10
done
[[ "$left" == 0 ]] || die "ลบ Auto Scaling group ไม่สำเร็จ รัน ./down.sh ซ้ำ"
if (( ${#instances[@]} )); then aws ec2 wait instance-terminated --instance-ids "${instances[@]}"; fi
for id in $(aws ec2 describe-launch-templates --filters "Name=launch-template-name,Values=$PROJECT" --query 'LaunchTemplates[].LaunchTemplateId' --output text); do
  aws ec2 delete-launch-template --launch-template-id "$id" > /dev/null
done

echo "ลบ load balancer"
if lb_arn="$(aws elbv2 describe-load-balancers --names "$PROJECT" --query 'LoadBalancers[0].LoadBalancerArn' --output text 2> /dev/null)"; then
  aws elbv2 delete-load-balancer --load-balancer-arn "$lb_arn"
  aws elbv2 wait load-balancers-deleted --load-balancer-arns "$lb_arn"
fi
if target="$(target_group 2> /dev/null)"; then aws elbv2 delete-target-group --target-group-arn "$target"; fi

delete_network
echo "ลบ IAM role"
delete_ec2_role
../leftovers.sh
