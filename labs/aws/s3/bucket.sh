# shellcheck shell=bash
# ชื่อ bucket ห้ามซ้ำกับใครในโลก จึงใส่เลขบัญชีและ Region ไว้ด้วย
account="$(aws sts get-caller-identity --query Account --output text)" || die "ยังไม่ได้ login ลอง: aws login"
# shellcheck disable=SC2034
bucket="$PROJECT-s3-$account-$AWS_REGION"
