#!/bin/bash
# EC2 รันไฟล์นี้ครั้งเดียวตอนเปิดเครื่องครั้งแรก  ดูผลที่ /var/log/cloud-init-output.log
set -euxo pipefail
RELEASE=v1

dnf install --assumeyes docker git
systemctl enable --now docker

git clone --depth 1 https://github.com/KerkaiwanMam/Lean-Devops.git /opt/lean-devops
docker build --build-arg APP_VERSION="$RELEASE-$(hostname -s)" --tag demo:ec2 /opt/lean-devops/labs/demo

cat > /usr/local/bin/run-demo <<'SCRIPT'
#!/bin/bash
# ใช้: run-demo [address ที่จะให้ฟัง]
set -euo pipefail
docker rm --force demo > /dev/null 2>&1 || true
docker run --detach --name demo --restart unless-stopped --publish "${1:-0.0.0.0}:80:8080" \
  --memory 256m --log-opt max-size=10m --log-opt max-file=3 \
  --read-only --cap-drop ALL --security-opt no-new-privileges demo:ec2
SCRIPT
chmod +x /usr/local/bin/run-demo
run-demo
