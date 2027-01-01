#!/bin/sh
# เปิด sshd แล้วส่งต่อให้ dockerd
set -eu
ssh-keygen -A > /dev/null
install -d -m 700 -o deploy -g deploy /home/deploy/.ssh
# key นี้ทำได้อย่างเดียวคือเรียก ssh-entry ไม่ได้ shell
printf 'command="/usr/local/bin/ssh-entry",restrict %s\n' "$DEPLOY_PUBKEY" > /home/deploy/.ssh/authorized_keys
chown deploy:deploy /home/deploy/.ssh/authorized_keys
echo "$DEPLOY_IMAGE" > /opt/demo/image
/usr/sbin/sshd -o PasswordAuthentication=no -o PermitRootLogin=no
exec dind dockerd --insecure-registry registry:5000
