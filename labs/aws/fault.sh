#!/usr/bin/env bash
# ทำให้ lab พังเพื่อฝึกไล่ปัญหา
#   ./fault.sh break <1-8|random>   ./fault.sh fix   ./fault.sh reveal
cd "$(dirname "$0")" || exit 1
source ./lib.sh
fault_file="${FAULT_FILE:-.fault}"

instance="$(instance_id)"
[[ -n "$instance" ]] || die "ยังไม่มี lab รัน ./up.sh ก่อน"
vpc="$(vpc_id)"
sg="$(sg_id)"
route_table="$(find_id describe-route-tables 'RouteTables[].RouteTableId' "Name=tag:Name,Values=$PROJECT-public")"
igw="$(find_id describe-internet-gateways 'InternetGateways[].InternetGatewayId')"
nacl="$(aws ec2 describe-network-acls --filters "Name=vpc-id,Values=$vpc" Name=default,Values=true \
  --query 'NetworkAcls[0].NetworkAclId' --output text)"

on_instance() { # รันคำสั่งในเครื่องผ่าน Systems Manager
  aws ssm send-command --document-name AWS-RunShellScript --instance-ids "$instance" \
    --parameters "commands=[\"$1\"]" --query Command.CommandId --output text > /dev/null
}
nacl_deny() { # nacl_deny <--ingress|--egress> <port เริ่ม> <port จบ>
  aws ec2 create-network-acl-entry --network-acl-id "$nacl" "$1" --rule-number 50 --protocol 6 \
    --port-range "From=$2,To=$3" --cidr-block 0.0.0.0/0 --rule-action deny
}
nacl_clear() {
  allow InvalidNetworkAclEntry.NotFound aws ec2 delete-network-acl-entry --network-acl-id "$nacl" "$1" --rule-number 50
}
all_traffic='IpProtocol=-1,IpRanges=[{CidrIp=0.0.0.0/0}]'

case "${1:-}" in
  break)
    [[ ! -e "$fault_file" ]] || die "ยังพังอยู่จากครั้งก่อน รัน ./fault.sh fix ก่อน"
    number="${2:-random}"
    [[ "$number" != random ]] || number=$(( RANDOM % 8 + 1 ))
    [[ "$number" =~ ^[1-8]$ ]] || die "เลือก 1-8 หรือ random"
    echo "$number" > "$fault_file"
    case "$number" in
      1) aws ec2 delete-route --route-table-id "$route_table" --destination-cidr-block 0.0.0.0/0 ;;
      2)
        cidr="$(aws ec2 describe-security-groups --group-ids "$sg" --query 'SecurityGroups[0].IpPermissions[0].IpRanges[0].CidrIp' --output text)"
        echo "2 $cidr" > "$fault_file" # จำ IP เดิมไว้ใช้ตอน fix
        aws ec2 revoke-security-group-ingress --group-id "$sg" --protocol tcp --port 80 --cidr "$cidr" > /dev/null
        ;;
      3) nacl_deny --ingress 80 80 ;;
      4) aws ec2 revoke-security-group-egress --group-id "$sg" --ip-permissions "$all_traffic" > /dev/null ;;
      5) on_instance "docker stop demo" ;;
      6) on_instance "run-demo 127.0.0.1" ;;
      7) nacl_deny --egress 1024 65535 ;;
      8)
        aws ec2 stop-instances --instance-ids "$instance" > /dev/null
        aws ec2 wait instance-stopped --instance-ids "$instance"
        aws ec2 start-instances --instance-ids "$instance" > /dev/null
        aws ec2 wait instance-running --instance-ids "$instance"
        ;;
    esac
    echo "พังแล้ว หาสาเหตุให้เจอ ยอมแพ้ใช้ ./fault.sh reveal"
    ;;
  reveal)
    [[ -e "$fault_file" ]] || die "ตอนนี้ไม่มีอะไรพังจาก script นี้"
    read -r number _ < "$fault_file"
    echo "ข้อ $number ดูคำอธิบายใน lessons/aws/5-linux-troubleshoot.md"
    ;;
  fix)
    [[ -e "$fault_file" ]] || die "ตอนนี้ไม่มีอะไรพังจาก script นี้"
    read -r number cidr < "$fault_file"
    case "$number" in
      1) allow RouteAlreadyExists aws ec2 create-route --route-table-id "$route_table" --destination-cidr-block 0.0.0.0/0 --gateway-id "$igw" ;;
      2) allow InvalidPermission.Duplicate aws ec2 authorize-security-group-ingress --group-id "$sg" --protocol tcp --port 80 --cidr "$cidr" ;;
      3) nacl_clear --ingress ;;
      4) allow InvalidPermission.Duplicate aws ec2 authorize-security-group-egress --group-id "$sg" --ip-permissions "$all_traffic" ;;
      5 | 6) on_instance "run-demo" ;;
      7) nacl_clear --egress ;;
      8) ;; # เครื่องปกติดี แค่ที่อยู่เปลี่ยน
    esac
    rm "$fault_file"
    echo "ซ่อมข้อ $number แล้ว ที่อยู่ตอนนี้: http://$(public_ip "$instance")/"
    ;;
  *) die "ใช้: ./fault.sh break <1-8|random> | fix | reveal" ;;
esac
