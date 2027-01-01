#!/usr/bin/env bash
# ใส่รหัสผ่านลงใน AWS Secrets Manager จำลอง   ใช้: ./put.sh รหัสผ่าน
# บัญชีจริง: aws secretsmanager put-secret-value --secret-id prod/orders/db --secret-string '{"password":"..."}'
set -euo pipefail
kubectl -n aws-lab exec deployment/aws -- python -c "
import json, sys, boto3
sm = boto3.client('secretsmanager', endpoint_url='http://localhost:5000', region_name='ap-southeast-1',
                  aws_access_key_id='lab', aws_secret_access_key='lab')
value = json.dumps({'password': sys.argv[1]})
try:
    sm.create_secret(Name='prod/orders/db', SecretString=value)
except sm.exceptions.ResourceExistsException:
    sm.put_secret_value(SecretId='prod/orders/db', SecretString=value)
print('บันทึกแล้ว')
" "${1:?ใส่รหัสผ่านใหม่}"
