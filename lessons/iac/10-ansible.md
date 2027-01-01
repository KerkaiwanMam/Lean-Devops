# 7.10 Ansible: ตั้งค่าข้างในเครื่อง

**จบตอนนี้ทำได้:** เขียน playbook และ role ที่รันซ้ำได้โดยไม่เปลี่ยนอะไร อัปเดตหลายเครื่องทีละเครื่อง และรู้ว่าเมื่อไรไม่ต้องใช้

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** SSH และ systemd จาก[บท 1](../01-linux.md)

## 1. ต่างจาก Terraform ตรงไหน

Terraform สร้าง**เครื่อง** ส่วน Ansible ตั้งค่า**ข้างในเครื่อง** ติดตั้ง package, วางไฟล์ config, เปิด service

| | Terraform | Ansible |
|---|---|---|
| คุยกับ | API ของ cloud | เครื่องผ่าน SSH |
| state | มี | ไม่มี ไปดูเครื่องจริงทุกครั้ง |
| ลบของออกจากโค้ด | ของจริงถูกลบ | **ไม่เกิดอะไร** ต้องเขียนว่าให้ลบ |
| ลำดับ | คำนวณเอง | บนลงล่าง |

ระบบในบท 6 ไม่ต้องใช้ Ansible เพราะเครื่องเกิดใหม่จาก user data และแทนที่ทั้งเครื่อง ระบบบน Kubernetes ก็เช่นกัน Ansible ยังจำเป็นกับ

- server ในบริษัทหรือ VM ที่มีอายุหลายปี
- เครื่องที่แทนที่ไม่ได้ เช่น database ที่ติดตั้งเอง
- งานครั้งเดียวกับหลายร้อยเครื่อง เช่นหมุน certificate
- ตั้งค่าอุปกรณ์ network

Ansible ไม่ต้องลงอะไรบนเครื่องปลายทาง ขอแค่ SSH และ Python

## 2. เตรียมเครื่องฝึก

```bash
pip install ansible-core ansible-lint     # Windows ใช้ใน WSL
cd labs/ansible
./hosts.sh up
ansible all -m ping
```

```console
web1 | SUCCESS => { "changed": false, "ping": "pong" }
web2 | SUCCESS => { "changed": false, "ping": "pong" }
```

ได้ Ubuntu 24.04 สองเครื่องใน Docker มี systemd และ SSH ครบเหมือน server จริง `ping` นี้ไม่ใช่ ping ของ network มันทดสอบว่า SSH เข้าได้และรัน Python ได้

## 3. Inventory: มีเครื่องอะไรบ้าง

```yaml
web:
  hosts:
    web1:
      ansible_port: 2221
    web2:
      ansible_port: 2222
  vars:
    ansible_host: 127.0.0.1
    ansible_user: deploy
```

`web` คือชื่อกลุ่ม บน AWS ใช้ [dynamic inventory](https://docs.ansible.com/projects/ansible/latest/collections/amazon/aws/aws_ec2_inventory.html) ซึ่งถามรายชื่อเครื่องจาก tag แทนการจดเอง

[`ansible.cfg`](../../labs/ansible/ansible.cfg) ของเราตั้ง `StrictHostKeyChecking=yes` ตัวอย่างบนเว็บมักให้ปิดเพื่อให้ผ่าน การปิดคือยอมคุยกับเครื่องที่อ้างว่าเป็น server ของเราโดยไม่ตรวจ lab นี้จด host key ไว้ก่อนแทน

## 4. Playbook และ role

```yaml
- name: ตั้งค่า web server
  hosts: web
  become: true      # ใช้ sudo
  serial: 1         # ทีละเครื่อง
  roles:
    - web
```

role คือโฟลเดอร์ที่จัดไว้ตามชื่อ ใช้ซ้ำได้เหมือน module

```text
roles/web/
├── defaults/main.yml      ค่าเริ่มต้นที่คนใช้แก้ได้
├── tasks/main.yml         สิ่งที่ทำ
├── handlers/main.yml      สิ่งที่ทำเมื่อมีการเปลี่ยน
└── templates/             ไฟล์ที่มีตัวแปร (Jinja2)
```

[`tasks/main.yml`](../../labs/ansible/roles/web/tasks/main.yml)

```yaml
- name: ติดตั้ง nginx
  ansible.builtin.apt:
    name: "{{ web_packages }}"
    state: present
    update_cache: true
    cache_valid_time: 3600

- name: ตั้งค่า nginx
  ansible.builtin.template:
    src: site.conf.j2
    dest: /etc/nginx/sites-available/default
    mode: "0644"
  notify: Reload nginx
```

แต่ละ task เรียก **module** หนึ่งตัว สังเกตว่าเขียน `state: present` ไม่ใช่ "install" บอกสภาพที่ต้องการ

## 5. รันครั้งแรก และครั้งที่สอง

```console
$ ansible-playbook site.yml
TASK [web : ติดตั้ง nginx] *****
changed: [web1]
...
RUNNING HANDLER [web : Reload nginx] *****
changed: [web1]

PLAY RECAP *****
web1   : ok=8   changed=5   unreachable=0   failed=0
web2   : ok=8   changed=5   unreachable=0   failed=0

$ curl 127.0.0.1:8081
สวัสดี จาก web1
```

รันซ้ำทันที

```console
web1   : ok=7   changed=0   unreachable=0   failed=0
web2   : ok=7   changed=0   unreachable=0   failed=0
```

**`changed=0` ในรอบที่สองคือเกณฑ์ว่า playbook เขียนถูก** ถ้ายังมี changed แปลว่ามี task ที่ทำซ้ำโดยไม่จำเป็น และวันที่มีการเปลี่ยนจริงจะแยกไม่ออก

## 6. idempotent หรือไม่ อยู่ที่ module

สอง task นี้ตั้งใจทำเรื่องเดียวกัน รันสามรอบ

```yaml
- ansible.builtin.shell: echo "127.0.0.1 db" >> /tmp/hosts
- ansible.builtin.lineinfile:
    path: /tmp/hosts2
    line: 127.0.0.1 db
    create: true
    mode: "0644"
```

```console
$ cat /tmp/hosts
127.0.0.1 db
127.0.0.1 db
127.0.0.1 db
$ cat /tmp/hosts2
127.0.0.1 db
```

`shell` และ `command` ไม่รู้ว่าคำสั่งข้างในทำอะไร จึงทำทุกครั้งและรายงาน changed ทุกครั้ง หา module เฉพาะก่อนเสมอ ถ้าไม่มีจริง ๆ ให้บอกเงื่อนไขเอง

```yaml
- ansible.builtin.command: /opt/app/install.sh
  args:
    creates: /opt/app/bin/app     # มีไฟล์นี้แล้วไม่ต้องทำ

- ansible.builtin.command: nginx -t
  changed_when: false             # แค่ตรวจ ไม่ได้เปลี่ยนอะไร
```

## 7. Handler: restart เมื่อจำเป็นเท่านั้น

`notify: Reload nginx` จะเรียก handler **ต่อเมื่อ task นั้น changed** และเรียกครั้งเดียวท้าย play แม้ถูก notify หลายครั้ง

role ของเราเรียกเร็วขึ้นด้วย `meta: flush_handlers` เพราะ task ถัดไปคือการตรวจว่าเว็บตอบ ถ้าไม่สั่ง มันจะตรวจ nginx ที่ยังใช้ config เก่า แล้วบอกว่าผ่าน

> **กับดัก:** play ล้มหลังวาง config แต่ก่อน handler ทำงาน รอบหน้าไฟล์ตรงแล้ว จึงไม่ changed และ**ไม่มีใคร reload** เครื่องรัน config เก่าไปเรื่อย ๆ ลดความเสี่ยงได้ด้วย `flush_handlers` หรือ `--force-handlers`

## 8. ดูก่อนทำ

```bash
ansible-playbook site.yml --check --diff
```

มีคนแก้หน้าเว็บและปิด nginx ใน web2

```console
TASK [web : วางหน้าเว็บ]
-hacked
+สวัสดี จาก web2
changed: [web2]
...
web1   : ok=5   changed=0
web2   : ok=5   changed=2
```

เป็นทั้ง plan และเครื่องตรวจ drift แต่**เชื่อได้น้อยกว่า plan ของ Terraform** เพราะไม่ได้ทำ task ก่อนหน้าจริง ลองกับเครื่องที่ว่างเปล่า

```console
fatal: [web1]: FAILED! => "No package matching 'nginx-light' is available"
```

โหมด check ไม่ได้อัปเดตรายชื่อ package จึงหา nginx ไม่เจอ ทั้งที่รันจริงผ่าน และ `command` จะถูกข้ามไปเลย

## 9. อัปเดตโดยไม่ล่มทั้งชุด

`serial: 1` ทำเครื่องแรกให้จบก่อนไปเครื่องถัดไป ลองส่ง config ที่ลืม `;`

```console
TASK [web : ตรวจ config ก่อนใช้] *****
fatal: [web1]: FAILED! => ... "cmd": ["nginx", "-t"] ...

PLAY RECAP *****
web1   : ok=4   changed=2   failed=1
```

มีแต่ web1 ในสรุป เพราะหยุดก่อนถึง web2 และแม้แต่ web1 ก็ยังตอบคนอยู่ เพราะ `nginx -t` ล้มก่อนถึง handler จึงไม่ได้ reload

สามอย่างทำงานด้วยกัน: **ตรวจก่อนใช้**, **ทีละเครื่อง**, **ตรวจว่าตอบก่อนไปต่อ** ถ้ามี 50 เครื่องใช้ `serial: [1, 5, "20%"]` เริ่มจากน้อยแล้วค่อยเร่ง

ระวัง ไฟล์ config ที่เสียยังค้างอยู่ใน web1 ถ้าเครื่อง restart มันจะเปิดไม่ขึ้น ต้องรัน playbook ที่แก้แล้วให้จบ

## 10. ความลับ: Ansible Vault

```console
$ ansible-vault encrypt secret.yml
$ head -2 secret.yml
$ANSIBLE_VAULT;1.1;AES256
36396239333439633633326632656332616565616132396231306631313862323536333662356363

$ ansible-playbook site.yml -e @secret.yml
[ERROR]: Attempting to decrypt but no vault secrets found.

$ ansible-playbook site.yml -e @secret.yml --vault-password-file .vault-pass
```

ไฟล์ที่เข้ารหัสแล้ว commit ได้ แต่ไฟล์รหัสผ่านห้าม commit ใส่ `no_log: true` กับ task ที่ใช้ความลับด้วย ไม่อย่างนั้น `--diff` หรือ error จะพิมพ์ค่าออกมา

บน AWS ดีกว่านี้คือให้เครื่องอ่านจาก Secrets Manager ด้วย role ของตัวเอง แล้วไม่ต้องมีรหัส Vault ให้ดูแล

## 11. ค่ามาจากไหน

Ansible มีที่ใส่ตัวแปรกว่า 20 ที่ จำแค่นี้ก่อน ล่างชนะบน

1. `roles/<role>/defaults/main.yml`
2. `group_vars/all.yml`
3. `group_vars/<กลุ่ม>.yml`
4. `host_vars/<เครื่อง>.yml`
5. `-e` ตอนสั่ง ชนะทุกอย่าง

ตั้งชื่อตัวแปรขึ้นต้นด้วยชื่อ role (`web_message`) กันชนกับ role อื่น `ansible-lint` ตรวจให้

## 12. ตอนไล่ปัญหา

| อาการ | ดู |
|---|---|
| `UNREACHABLE` | SSH ไปไม่ถึง ลอง `ssh -i key -p 2221 deploy@127.0.0.1` ตรง ๆ |
| `Host key verification failed` | ไม่เคยจดเครื่องนี้ไว้ หรือเครื่องถูกสร้างใหม่ |
| `Missing sudo password` | `become` ต้องใช้รหัส ใส่ `-K` |
| ค่าใน inventory ไม่ใช่ที่คิด | `ansible-inventory --host web1` ส่วนค่าจาก role ให้ใส่ task `ansible.builtin.debug` ชั่วคราว |
| อยากรู้ว่าทำอะไรบ้าง | `-vvv` |
| ทำต่อจากจุดที่ล้ม | `--start-at-task="..."` |
| ลองเครื่องเดียว | `--limit web1` |

## 13. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ทุกอย่างในข้อ 2–10 รันจริงกับ ansible-core 2.22.1 และเครื่องฝึก 2 เครื่อง CI ตรวจซ้ำสามเรื่อง ([`test.sh`](../../labs/ansible/test.sh)): รอบสอง `changed=0`, เปิด nginx ที่ถูกปิดกลับมา และ config เสียหยุดก่อนถึงเครื่องที่สองโดยเว็บยังตอบ ยังไม่ได้รันกับ EC2 จริงหรือ dynamic inventory

## แบบฝึก

1. รันสองรอบจนได้ `changed=0`
2. เปลี่ยน `web_message` เฉพาะ web2 ผ่าน `host_vars/web2.yml`
3. เพิ่ม task ตั้ง timezone เป็น `Asia/Bangkok` ให้รันซ้ำแล้ว `changed=0`
4. ลบ task `วางหน้าเว็บ` ออกแล้วรัน ไฟล์หายจากเครื่องไหม ต่างจาก Terraform อย่างไร
5. **ทำให้พัง:** ใส่ config เสียสองแบบ มีและไม่มี `serial: 1` เทียบกันว่ากี่เครื่องที่โดน
6. **โจทย์ซ่อม:** playbook ติดตั้ง Docker ด้วย `shell: curl https://get.docker.com | sh` รันทุกคืนและ changed ทุกคืน บอกปัญหาสองข้อและแก้

<details><summary>แนวตอบข้อ 3 และ 6</summary>

ข้อ 3: ติดตั้ง `tzdata` ด้วย `apt` แล้วใช้ `ansible.builtin.file` ทำ link จาก `/etc/localtime` ไป `/usr/share/zoneinfo/Asia/Bangkok` (`state: link`, `force: true`) ไม่ต้องใช้ `command` เลยจึง idempotent เอง

ข้อ 6: (1) ติดตั้งซ้ำทุกคืน ไม่ idempotent (2) รันโค้ดจากอินเทอร์เน็ตด้วยสิทธิ์ root โดยไม่ได้ตรึงเวอร์ชัน วันหนึ่ง Docker จะขยับเวอร์ชันเองตอนกลางคืน แก้ด้วยการเพิ่ม repository ของ Docker พร้อม key แล้วใช้ `apt` ระบุเวอร์ชัน
</details>

## เช็กความเข้าใจ

1. ลบ task ออกจาก playbook แล้วของในเครื่องหายไหม
2. ทำไม `shell: echo x >> file` ไม่ idempotent และควรใช้อะไร
3. handler ทำงานเมื่อไร
4. `--check` ผ่าน รับประกันว่ารันจริงผ่านไหม
5. ระบบที่เป็น container ทั้งหมดต้องใช้ Ansible ไหม

<details><summary>เฉลย</summary>

1. ไม่หาย Ansible ไม่มี state ต้องเขียน `state: absent`
2. เพิ่มบรรทัดทุกครั้ง ใช้ `lineinfile` หรือ `template`
3. เมื่อ task ที่ notify มัน changed และทำครั้งเดียวท้าย play หรือเมื่อสั่ง `flush_handlers`
4. ไม่ task ก่อนหน้าไม่ได้ทำจริง และ `command` ถูกข้าม
5. ส่วนใหญ่ไม่ต้อง ตั้งค่าใน image แล้วแทนที่ทั้งตัว
</details>

## อ่านต่อ

- [Ansible: Getting started](https://docs.ansible.com/projects/ansible/latest/getting_started/index.html)
- [ลำดับความสำคัญของตัวแปร](https://docs.ansible.com/projects/ansible/latest/playbook_guide/playbooks_variables.html#understanding-variable-precedence)
- [Roles](https://docs.ansible.com/projects/ansible/latest/playbook_guide/playbooks_reuse_roles.html)

[← 7.9](9-cloudformation.md) · [กลับไปภาพรวมบท 7](../07-iac.md)
