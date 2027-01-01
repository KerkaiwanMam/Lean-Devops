#!/usr/bin/env bash
# สร้าง bucket ที่ตั้งค่าปลอดภัยสำหรับฝึก  ใช้: ./up.sh
cd "$(dirname "$0")" || exit 1
source ../lib.sh
source ./bucket.sh

if [[ "$AWS_REGION" == us-east-1 ]]; then # Region นี้ห้ามระบุ LocationConstraint
  aws s3api create-bucket --bucket "$bucket" > /dev/null
else
  aws s3api create-bucket --bucket "$bucket" --create-bucket-configuration "LocationConstraint=$AWS_REGION" > /dev/null
fi
# bucket ใหม่เปิดสองอย่างนี้ให้อยู่แล้ว เขียนไว้เพื่อให้เห็นและกันคนเปลี่ยน
aws s3api put-public-access-block --bucket "$bucket" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-ownership-controls --bucket "$bucket" \
  --ownership-controls 'Rules=[{ObjectOwnership=BucketOwnerEnforced}]'
aws s3api put-bucket-versioning --bucket "$bucket" --versioning-configuration Status=Enabled
aws s3api put-bucket-lifecycle-configuration --bucket "$bucket" --lifecycle-configuration file://lifecycle.json > /dev/null
aws s3api put-bucket-policy --bucket "$bucket" --policy "$(sed "s/BUCKET/$bucket/g" https-only.json)"
aws s3api put-bucket-tagging --bucket "$bucket" --tagging "TagSet=[{Key=Project,Value=$PROJECT}]"
echo "$bucket"
