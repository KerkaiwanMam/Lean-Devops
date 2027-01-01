#!/usr/bin/env bash
# ทดสอบ template กับ AWS จำลอง  ต้องมี: cfn-lint, AWS CLI, moto[server]
set -euo pipefail
cd "$(dirname "$0")"
EMULATOR_PORT=$(( 20000 + RANDOM % 20000 ))
export EMULATOR_PORT
# shellcheck source=labs/terraform/env.sh
source ../terraform/env.sh
cfn-lint network.yaml

HTTP_PROXY="" moto_server -p "$EMULATOR_PORT" > /dev/null 2>&1 &
trap 'kill $!' EXIT
for _ in $(seq 60); do curl --silent --output /dev/null "$AWS_ENDPOINT_URL/moto-api/" && break; sleep 0.5; done

who() { aws ec2 describe-security-groups --filters Name=description,Values=web --query 'SecurityGroups[].IpPermissions[].IpRanges[].CidrIp' --output text; }
aws cloudformation deploy --stack-name cfn-dev --template-file network.yaml --parameter-overrides WebCidr=203.0.113.7/32 > /dev/null
[[ "$(who)" == 203.0.113.7/32 ]]
aws cloudformation deploy --stack-name cfn-dev --template-file network.yaml --parameter-overrides WebCidr=198.51.100.0/24 > /dev/null
[[ "$(who)" == 198.51.100.0/24 ]]
aws cloudformation delete-stack --stack-name cfn-dev
[[ -z "$(who)" ]]
echo "ok: cloudformation"
