#!/usr/bin/env bash
# สร้าง VPC และ EC2 ที่รันแอป demo  ใช้: ./up.sh [--yes]
# มีค่าใช้จ่าย: EC2, disk 8 GB และ public IPv4 หนึ่งตัว  ลบด้วย ./down.sh
cd "$(dirname "$0")" || exit 1
source ./lib.sh
source ./network.sh

account="$(aws sts get-caller-identity --query Account --output text)" || die "ยังไม่ได้ login ลอง: aws login"
[[ -z "$(vpc_id)" ]] || die "มี lab นี้อยู่แล้วใน $AWS_REGION รัน ./down.sh ก่อน"
my_ip="$(find_my_ip)"

echo "บัญชี $account  region $AWS_REGION  เปิดเว็บให้เฉพาะ $my_ip"
if [[ "${1:-}" != --yes ]]; then
  read -r -p "สร้างเลยไหม (พิมพ์ yes) " answer
  [[ "$answer" == yes ]] || die "ยกเลิก"
fi
trap 'echo "สร้างไม่สำเร็จ รัน ./down.sh เพื่อลบส่วนที่สร้างไปแล้ว" >&2' ERR

echo "1/4 network"
create_network

echo "2/4 security group: รับ port 80 จาก IP ของเราเท่านั้น ไม่เปิด SSH"
sg="$(aws ec2 create-security-group --vpc-id "$vpc" --group-name "$PROJECT-web" --description "demo web" \
  --tag-specifications "$(tags security-group web)" --query GroupId --output text)"
aws ec2 authorize-security-group-ingress --group-id "$sg" --protocol tcp --port 80 --cidr "$my_ip/32" > /dev/null

echo "3/4 IAM role สำหรับ Session Manager"
create_ec2_role iam/ec2-trust.json

echo "4/4 EC2"
ami="$(latest_ami)"
launch() {
  aws ec2 run-instances --image-id "$ami" --instance-type "${INSTANCE_TYPE:-t3.micro}" \
    --iam-instance-profile "Name=$ROLE" --user-data file://user-data.sh \
    --network-interfaces "DeviceIndex=0,SubnetId=$public_a,Groups=$sg,AssociatePublicIpAddress=true" \
    --metadata-options HttpTokens=required,HttpPutResponseHopLimit=1 \
    --credit-specification CpuCredits=unlimited \
    --block-device-mappings 'DeviceName=/dev/xvda,Ebs={VolumeSize=8,VolumeType=gp3,Encrypted=true,DeleteOnTermination=true}' \
    --tag-specifications "$(tags instance web)" "$(tags volume web)" \
    --query 'Instances[0].InstanceId' --output text
}
instance="" error="$(mktemp)"
for _ in $(seq 10); do # IAM ใช้เวลาหลายวินาทีกว่า profile ใหม่จะใช้ได้
  if instance="$(launch 2> "$error")"; then break; fi
  grep --quiet "Invalid IAM Instance Profile" "$error" || { cat "$error" >&2; false; }
  sleep 5
done
rm -f "$error"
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
