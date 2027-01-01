# shellcheck shell=bash
# ชี้ Terraform และ AWS CLI ไปที่ AWS จำลองในเครื่อง  ใช้: source env.sh
# key เป็นของปลอม จึงไม่มีทางไปแตะบัญชีจริงหรือเสียเงิน
export AWS_ENDPOINT_URL="http://127.0.0.1:${EMULATOR_PORT:-5000}"
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_REGION=ap-southeast-1 AWS_DEFAULT_REGION=ap-southeast-1 AWS_PAGER=""
unset AWS_PROFILE AWS_SESSION_TOKEN
# S3 บางคำสั่งเรียกชื่อ <เลขบัญชี>.127.0.0.1 ซึ่งไม่มีจริง จึงให้ส่งผ่าน AWS จำลองแทนการหา DNS
export HTTP_PROXY="$AWS_ENDPOINT_URL" NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost
# IP ตัวอย่างสำหรับ live/ ตอนใช้ AWS จริงให้ใส่ของตัวเอง
export TF_VAR_allowed_cidrs='["203.0.113.7/32"]'
# ทุกโฟลเดอร์ใช้ provider ที่ดาวน์โหลดแล้วร่วมกัน (ตัวละหลายร้อย MB)
export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-$HOME/.terraform.d/plugin-cache}"
mkdir -p "$TF_PLUGIN_CACHE_DIR"
