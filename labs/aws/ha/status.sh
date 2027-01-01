#!/usr/bin/env bash
# ดูว่าเครื่องไหนพร้อม และ Auto Scaling กำลังทำอะไร
cd "$(dirname "$0")" || exit 1
source ./common.sh

echo "ที่อยู่: http://$(aws elbv2 describe-load-balancers --names "$PROJECT" --query 'LoadBalancers[0].DNSName' --output text)/version"
echo "สุขภาพในสายตา load balancer:"
aws elbv2 describe-target-health --target-group-arn "$(target_group)" --output text \
  --query 'TargetHealthDescriptions[].[Target.Id,TargetHealth.State,TargetHealth.Reason]'
echo "เครื่องในกลุ่ม:"
aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$PROJECT" --output text \
  --query 'AutoScalingGroups[0].Instances[].[InstanceId,AvailabilityZone,LifecycleState,HealthStatus]'
echo "เหตุการณ์ล่าสุด:"
aws autoscaling describe-scaling-activities --auto-scaling-group-name "$PROJECT" --max-items 5 --output text \
  --query 'Activities[].[StartTime,StatusCode,Description]'
