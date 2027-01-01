#!/usr/bin/env bash
# แสดงของที่คิดเงินและยังเหลืออยู่ "ทั้ง region" ไม่ใช่แค่ของ lab นี้ อ่านอย่างเดียว ไม่ลบอะไร
# ใช้: ./leftovers.sh   หรือ  AWS_REGION=us-east-1 ./leftovers.sh
cd "$(dirname "$0")" || exit 1
source ./lib.sh

found=0
show() { # show <ชื่อ> คำสั่ง...
  local name="$1" output; shift
  if ! output="$("$@" --output text 2>&1)"; then
    echo "? $name: ตรวจไม่ได้ ($(tail -n 1 <<< "$output"))"; found=1
  elif [[ -n "$output" && "$output" != None ]]; then
    echo "! $name"; while IFS= read -r line; do echo "    $line"; done <<< "$output"; found=1
  fi
}
echo "ของที่คิดเงินใน $AWS_REGION:"
show "EC2 ที่ยังไม่ถูกลบ" aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query 'Reservations[].Instances[].[InstanceId,InstanceType,State.Name]'
show "Disk (EBS)" aws ec2 describe-volumes --query 'Volumes[].[VolumeId,Size,State]'
show "Snapshot" aws ec2 describe-snapshots --owner-ids self --query 'Snapshots[].[SnapshotId,VolumeSize]'
show "Elastic IP" aws ec2 describe-addresses --query 'Addresses[].[PublicIp,AssociationId]'
show "NAT Gateway" aws ec2 describe-nat-gateways --filter Name=state,Values=pending,available --query 'NatGateways[].[NatGatewayId,VpcId]'
show "VPC endpoint แบบ interface" aws ec2 describe-vpc-endpoints --filters Name=vpc-endpoint-type,Values=Interface \
  --query 'VpcEndpoints[].[VpcEndpointId,ServiceName]'
show "Load balancer" aws elbv2 describe-load-balancers --query 'LoadBalancers[].[LoadBalancerName,Type]'
show "Auto Scaling group (สร้าง EC2 ใหม่เองถ้าลบแค่เครื่อง)" aws autoscaling describe-auto-scaling-groups \
  --query 'AutoScalingGroups[].[AutoScalingGroupName,DesiredCapacity]'
show "RDS" aws rds describe-db-instances --query 'DBInstances[].[DBInstanceIdentifier,DBInstanceStatus]'
show "RDS snapshot ที่สร้างเอง" aws rds describe-db-snapshots --snapshot-type manual --query 'DBSnapshots[].[DBSnapshotIdentifier,AllocatedStorage]'
show "EFS" aws efs describe-file-systems --query 'FileSystems[].[FileSystemId,SizeInBytes.Value]'
show "EKS cluster" aws eks list-clusters --query 'clusters[]'
echo "ของที่ไม่ผูกกับ Region:"
show "S3 bucket" aws s3api list-buckets --query 'Buckets[].Name'
show "Route 53 hosted zone" aws route53 list-hosted-zones --query 'HostedZones[].Name'
show "CloudFront" aws cloudfront list-distributions --query 'DistributionList.Items[].[Id,DomainName]'
if (( found )); then
  echo "ตรวจรายการข้างบนว่าตั้งใจเก็บไว้หรือไม่"
else
  echo "ไม่พบในรายการที่ตรวจ ให้ดูหน้า Billing อีกครั้งในวันถัดไป และตรวจ region อื่นที่เคยใช้"
fi
