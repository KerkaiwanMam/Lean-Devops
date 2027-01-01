#!/usr/bin/env bash
# เครื่องฝึก 2 เครื่องใน Docker  ใช้: ./hosts.sh up | down
set -euo pipefail
cd "$(dirname "$0")"

case "${1:-}" in
  up)
    [[ -f key ]] || ssh-keygen -q -t ed25519 -N "" -f key
    docker build --quiet --tag ansible-host . > /dev/null
    for n in 1 2; do
      docker run --detach --name "web$n" --privileged --cgroupns private --tmpfs /run --tmpfs /tmp \
        --publish "127.0.0.1:222$n:22" --publish "127.0.0.1:808$n:80" ansible-host > /dev/null
      until docker exec "web$n" systemctl is-active --quiet ssh.socket 2> /dev/null; do sleep 0.5; done
      docker cp --quiet key.pub "web$n:/home/deploy/.ssh/authorized_keys"
      docker exec "web$n" chown deploy:deploy /home/deploy/.ssh/authorized_keys
      # จำ host key ไว้ก่อน จะได้ไม่ต้องปิดการตรวจ
      echo "[127.0.0.1]:222$n $(docker exec "web$n" cut -d' ' -f1,2 /etc/ssh/ssh_host_ed25519_key.pub)" >> known_hosts
    done
    echo "พร้อมแล้ว ลอง: ansible all -m ping"
    ;;
  down)
    docker rm --force web1 web2 > /dev/null 2>&1 || true
    rm -f key key.pub known_hosts
    ;;
  *) sed -n '2p' "$0"; exit 2 ;;
esac
