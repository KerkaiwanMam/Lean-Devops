#!/usr/bin/env bash
# สร้าง VPC และ EC2 ที่รันแอป demo  ใช้: ./up.sh [--yes]
# มีค่าใช้จ่าย: EC2, disk 8 GB และ public IPv4 หนึ่งตัว  ลบด้วย ./down.sh
cd "$(dirname "$0")" || exit 1
source ./lib.sh

account="$(aws sts get-caller-identity --query Account --output text)" || die "ยังไม่ได้ login ลอง: aws login"
[[ -z "$(vpc_id)" ]] || die "มี lab นี้อยู่แล้วใน $AWS_REGION รัน ./down.sh ก่อน"
my_ip="${MY_IP:-$(curl --fail --silent https://checkip.amazonaws.com)}"
[[ "$my_ip" =~ ^[0-9]+(\.[0-9]+){3}$ ]] || die "หา IP ของเราไม่ได้ ตั้งเองด้วย MY_IP=1.2.3.4"

echo "บัญชี $account  region $AWS_REGION  เปิดเว็บให้เฉพาะ $my_ip"
if [[ "${1:-}" != --yes ]]; then
  read -r -p "สร้างเลยไหม (พิมพ์ yes) " answer
  [[ "$answer" == yes ]] || die "ยกเลิก"
fi
trap 'echo "สร้างไม่สำเร็จ รัน ./down.sh เพื่อลบส่วนที่สร้างไปแล้ว" >&2' ERR

tags() { echo "ResourceType=$1,Tags=[{Key=Project,Value=$PROJECT},{Key=Name,Value=$PROJECT-$2}]"; }

echo "1/4 network"
vpc="$(aws ec2 create-vpc --cidr-block 10.20.0.0/16 --tag-specifications "$(tags vpc main)" --query Vpc.VpcId --output text)"
aws ec2 modify-vpc-attribute --vpc-id "$vpc" --enable-dns-hostnames
igw="$(aws ec2 create-internet-gateway --tag-specifications "$(tags internet-gateway igw)" \
  --query InternetGateway.InternetGatewayId --output text)"
aws ec2 attach-internet-gateway --internet-gateway-id "$igw" --vpc-id "$vpc"

read -r az_a az_b <<< "$(aws ec2 describe-availability-zones --filters Name=opt-in-status,Values=opt-in-not-required \
  --query 'AvailabilityZones[:2].ZoneName' --output text)"
subnet() { # subnet <ชื่อ> <CIDR> <AZ>
  aws ec2 create-subnet --vpc-id "$vpc" --cidr-block "$2" --availability-zone "$3" \
    --tag-specifications "$(tags subnet "$1")" --query Subnet.SubnetId --output text
}
public_a="$(subnet public-a 10.20.1.0/24 "$az_a")"
public_b="$(subnet public-b 10.20.2.0/24 "$az_b")"
private_a="$(subnet private-a 10.20.11.0/24 "$az_a")"
private_b="$(subnet private-b 10.20.12.0/24 "$az_b")"

route_table() { # route_table <ชื่อ> <subnet>...
  local id
  id="$(aws ec2 create-route-table --vpc-id "$vpc" --tag-specifications "$(tags route-table "$1")" \
    --query RouteTable.RouteTableId --output text)"
  for s in "${@:2}"; do aws ec2 associate-route-table --route-table-id "$id" --subnet-id "$s" > /dev/null; done
  echo "$id"
}
public_rt="$(route_table public "$public_a" "$public_b")"
route_table private "$private_a" "$private_b" > /dev/null # ไม่มีทางออกอินเทอร์เน็ต
aws ec2 create-route --route-table-id "$public_rt" --destination-cidr-block 0.0.0.0/0 --gateway-id "$igw" > /dev/null

echo "2/4 security group: รับ port 80 จาก IP ของเราเท่านั้น ไม่เปิด SSH"
sg="$(aws ec2 create-security-group --vpc-id "$vpc" --group-name "$PROJECT-web" --description "demo web" \
  --tag-specifications "$(tags security-group web)" --query GroupId --output text)"
aws ec2 authorize-security-group-ingress --group-id "$sg" --protocol tcp --port 80 --cidr "$my_ip/32" > /dev/null

echo "3/4 IAM role สำหรับ Session Manager"
aws iam create-role --role-name "$ROLE" --tags "Key=Project,Value=$PROJECT" \
  --assume-role-policy-document file://iam/ec2-trust.json > /dev/null
aws iam attach-role-policy --role-name "$ROLE" --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore
aws iam create-instance-profile --instance-profile-name "$ROLE" > /dev/null
aws iam add-role-to-instance-profile --instance-profile-name "$ROLE" --role-name "$ROLE"

echo "4/4 EC2"
ami="$(aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --query Parameter.Value --output text)"
launch() {
  aws ec2 run-instances --image-id "$ami" --instance-type "${INSTANCE_TYPE:-t3.micro}" \
    --iam-instance-profile "Name=$ROLE" --user-data file://user-data.sh \
    --network-interfaces "DeviceIndex=0,SubnetId=$public_a,Groups=$sg,AssociatePublicIpAddress=true" \
    --metadata-options HttpTokens=required,HttpPutResponseHopLimit=1 \
    --credit-specification CpuCredits=standard \
    --block-device-mappings 'DeviceName=/dev/xvda,Ebs={VolumeSize=8,VolumeType=gp3,Encrypted=true,DeleteOnTermination=true}' \
    --tag-specifications "$(tags instance web)" "$(tags volume web)" \
    --query 'Instances[0].InstanceId' --output text
}
instance=""
for _ in $(seq 10); do # IAM ใช้เวลาหลายวินาทีกว่า profile ใหม่จะใช้ได้
  if instance="$(launch 2> launch.err)"; then break; fi
  grep --quiet "Invalid IAM Instance Profile" launch.err || { cat launch.err >&2; rm -f launch.err; false; }
  sleep 5
done
rm -f launch.err
[[ -n "$instance" ]] || false
aws ec2 wait instance-running --instance-ids "$instance"

cat <<MSG

สร้างแล้ว: $instance
รอ 3-5 นาทีให้เครื่องติดตั้ง Docker และ build แอป แล้วลอง
  curl http://$(public_ip "$instance")/version
เข้าเครื่อง:
  aws ssm start-session --region $AWS_REGION --target $instance
เลิกเรียนแล้วลบ: ./down.sh
MSG
