# shellcheck shell=bash
# network ที่ lab ของ EC2 และ load balancer ใช้ร่วมกัน
# ตั้งตัวแปร: vpc public_a public_b (ไม่มีทางออกอินเทอร์เน็ตจาก private)

tags() { echo "ResourceType=$1,Tags=[{Key=Project,Value=$PROJECT},{Key=Name,Value=$PROJECT-$2}]"; }

subnet() { # subnet <ชื่อ> <CIDR> <AZ>
  aws ec2 create-subnet --vpc-id "$vpc" --cidr-block "$2" --availability-zone "$3" \
    --tag-specifications "$(tags subnet "$1")" --query Subnet.SubnetId --output text
}

route_table() { # route_table <ชื่อ> <subnet>...
  local id
  id="$(aws ec2 create-route-table --vpc-id "$vpc" --tag-specifications "$(tags route-table "$1")" \
    --query RouteTable.RouteTableId --output text)"
  for s in "${@:2}"; do aws ec2 associate-route-table --route-table-id "$id" --subnet-id "$s" > /dev/null; done
  echo "$id"
}

create_network() {
  local igw az_a az_b private_a private_b public_rt
  vpc="$(aws ec2 create-vpc --cidr-block 10.20.0.0/16 --tag-specifications "$(tags vpc main)" --query Vpc.VpcId --output text)"
  aws ec2 modify-vpc-attribute --vpc-id "$vpc" --enable-dns-hostnames
  igw="$(aws ec2 create-internet-gateway --tag-specifications "$(tags internet-gateway igw)" \
    --query InternetGateway.InternetGatewayId --output text)"
  aws ec2 attach-internet-gateway --internet-gateway-id "$igw" --vpc-id "$vpc"

  read -r az_a az_b <<< "$(aws ec2 describe-availability-zones --filters Name=opt-in-status,Values=opt-in-not-required \
    --query 'AvailabilityZones[:2].ZoneName' --output text)"
  public_a="$(subnet public-a 10.20.1.0/24 "$az_a")"
  public_b="$(subnet public-b 10.20.2.0/24 "$az_b")"
  private_a="$(subnet private-a 10.20.11.0/24 "$az_a")"
  private_b="$(subnet private-b 10.20.12.0/24 "$az_b")"

  public_rt="$(route_table public "$public_a" "$public_b")"
  route_table private "$private_a" "$private_b" > /dev/null # ไม่มีทางออกอินเทอร์เน็ต
  aws ec2 create-route --route-table-id "$public_rt" --destination-cidr-block 0.0.0.0/0 --gateway-id "$igw" > /dev/null
}

delete_security_groups() {
  local id
  for _ in $(seq 30); do # กลุ่มที่อ้างกัน หรือ load balancer ที่เพิ่งลบ ทำให้ต้องลองซ้ำ
    for id in $(sg_id); do allow "DependencyViolation|InvalidGroup.InUse" aws ec2 delete-security-group --group-id "$id"; done
    [[ -n "$(sg_id)" ]] || return 0
    sleep 10
  done
  die "ลบ security group ไม่ได้: $(sg_id)"
}

delete_network() {
  local vpc id
  for vpc in $(vpc_id); do
    echo "ลบ network: $vpc"
    delete_security_groups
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
}
