#!/usr/bin/env bash
# ลบทุกอย่างที่ up.sh สร้าง รันซ้ำได้  ใช้: ./down.sh
cd "$(dirname "$0")" || exit 1
source ./lib.sh

mapfile -t instances < <(instance_id)
if (( ${#instances[@]} )); then
  echo "ลบ EC2: ${instances[*]}"
  aws ec2 terminate-instances --instance-ids "${instances[@]}" > /dev/null
  aws ec2 wait instance-terminated --instance-ids "${instances[@]}"
fi

for vpc in $(vpc_id); do
  echo "ลบ network: $vpc"
  for id in $(sg_id); do aws ec2 delete-security-group --group-id "$id" > /dev/null; done
  for id in $(find_id describe-route-tables 'RouteTables[].Associations[].RouteTableAssociationId'); do
    aws ec2 disassociate-route-table --association-id "$id"
  done
  for id in $(find_id describe-subnets 'Subnets[].SubnetId'); do aws ec2 delete-subnet --subnet-id "$id"; done
  for id in $(find_id describe-route-tables 'RouteTables[].RouteTableId'); do aws ec2 delete-route-table --route-table-id "$id"; done
  for id in $(find_id describe-internet-gateways 'InternetGateways[].InternetGatewayId'); do
    allow Gateway.NotAttached aws ec2 detach-internet-gateway --internet-gateway-id "$id" --vpc-id "$vpc"
    aws ec2 delete-internet-gateway --internet-gateway-id "$id"
  done
  aws ec2 delete-vpc --vpc-id "$vpc"
done

echo "ลบ IAM role"
allow NoSuchEntity aws iam remove-role-from-instance-profile --instance-profile-name "$ROLE" --role-name "$ROLE"
allow NoSuchEntity aws iam delete-instance-profile --instance-profile-name "$ROLE"
allow NoSuchEntity aws iam detach-role-policy --role-name "$ROLE" --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore
allow NoSuchEntity aws iam delete-role --role-name "$ROLE"
rm -f .fault

./leftovers.sh
