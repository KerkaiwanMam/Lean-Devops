# shellcheck shell=bash
# แยกชื่อจาก lab EC2 จึงเปิดพร้อมกันและลบแยกกันได้
export PROJECT=lean-devops-ha
source ../lib.sh
source ../network.sh

# script ติดตั้งแอปเดียวกับ lab EC2 แต่เปลี่ยนชื่อเวอร์ชัน
launch_template_data() { # launch_template_data <release> <AMI> <security group>
  python3 - "$@" "$ROLE" "$PROJECT" "${INSTANCE_TYPE:-t3.micro}" <<'PY'
import base64, json, pathlib, sys

release, ami, group, role, project, instance_type = sys.argv[1:]
script = pathlib.Path("../user-data.sh").read_text().replace("RELEASE=v1\n", f"RELEASE={release}\n")
tags = [{"Key": "Project", "Value": project}, {"Key": "Name", "Value": f"{project}-app"}]
print(json.dumps({
    "ImageId": ami,
    "InstanceType": instance_type,
    "IamInstanceProfile": {"Name": role},
    "UserData": base64.b64encode(script.encode()).decode(),
    "NetworkInterfaces": [{"DeviceIndex": 0, "AssociatePublicIpAddress": True, "Groups": [group]}],
    "MetadataOptions": {"HttpTokens": "required", "HttpPutResponseHopLimit": 1},
    "CreditSpecification": {"CpuCredits": "unlimited"},
    "BlockDeviceMappings": [{"DeviceName": "/dev/xvda", "Ebs": {
        "VolumeSize": 8, "VolumeType": "gp3", "Encrypted": True, "DeleteOnTermination": True}}],
    "TagSpecifications": [{"ResourceType": kind, "Tags": tags} for kind in ("instance", "volume")],
}))
PY
}
target_group() {
  aws elbv2 describe-target-groups --names "$PROJECT" --query 'TargetGroups[0].TargetGroupArn' --output text
}
