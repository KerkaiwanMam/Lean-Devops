#!/usr/bin/env bash
# ทดสอบ playbook กับเครื่องฝึกสองเครื่อง  ต้องมี Docker, ansible-core และ ansible-lint
set -euo pipefail
cd "$(dirname "$0")"
trap './hosts.sh down' EXIT
ansible-lint --offline
./hosts.sh up

run() { ansible-playbook site.yml > run.log 2>&1; }
changed() { grep -o 'changed=[0-9]*' run.log | cut -d= -f2 | paste -sd+ - | bc; }

run
[[ "$(curl --silent http://127.0.0.1:8081/)" == "สวัสดี จาก web1" && "$(curl --silent http://127.0.0.1:8082/)" == "สวัสดี จาก web2" ]]
run
[[ "$(changed)" == 0 ]] || { cat run.log; echo "FAIL: รอบสองต้องไม่เปลี่ยนอะไร"; exit 1; }
echo "ok: รอบสอง changed=0"

docker exec web2 systemctl stop nginx
run
curl --fail --silent http://127.0.0.1:8082/healthz > /dev/null
[[ "$(changed)" == 1 ]]
echo "ok: เปิด nginx ที่ถูกปิดกลับมา"

# config เสียที่เครื่องแรก ต้องหยุดก่อน reload และไม่ไปถึงเครื่องที่สอง
cp roles/web/templates/site.conf.j2 site.bak
trap 'mv site.bak roles/web/templates/site.conf.j2; ./hosts.sh down; rm -f run.log' EXIT
sed -i.tmp 's/charset utf-8;/charset utf-8/' roles/web/templates/site.conf.j2
rm roles/web/templates/site.conf.j2.tmp
if run; then echo "FAIL: config เสียต้องไม่ผ่าน"; exit 1; fi
if grep --quiet '^web2' run.log; then echo "FAIL: ต้องไม่ไปถึง web2"; exit 1; fi
curl --fail --silent http://127.0.0.1:8081/healthz > /dev/null
echo "ok: หยุดก่อนถึงเครื่องที่สอง และเว็บยังตอบ"
