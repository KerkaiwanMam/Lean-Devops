# บทที่ 1: Linux และ shell

**เป้าหมาย:** ดูแล service บน Linux ได้ และหาสาเหตุเมื่อเครื่องมีปัญหาได้โดยไม่ต้องเดา

เตรียมเครื่อง: Ubuntu ใน VM (เช่น Multipass หรือ VirtualBox) หรือ WSL2 แนะนำ VM เพราะทำพังแล้วสร้างใหม่ได้

## 1.1 ไฟล์และสิทธิ์

- ที่อยู่สำคัญ: `/etc` config, `/var/log` log, `/proc` ข้อมูล kernel และ process, `/home` ไฟล์ผู้ใช้
- สิทธิ์ `rwx` แบ่งเป็น owner, group, other เช่น `640` คือ owner อ่านเขียน, group อ่าน, คนอื่นไม่ได้เลย
- บน directory นั้น `x` หมายถึง "เข้าไปได้" ถ้าขาด `x` แม้แค่ชั้นเดียวใน path จะเปิดไฟล์ข้างในไม่ได้
- `chmod 777` ไม่ใช่วิธีแก้ปัญหาสิทธิ์ ให้หาว่า process รันด้วย user ไหน แล้วให้สิทธิ์เท่าที่จำเป็น

## 1.2 Process และ signal

- `SIGTERM` (15) ขอให้ปิดอย่างเรียบร้อย ส่วน `SIGKILL` (9) ปิดทันทีโดย process ไม่มีโอกาสเก็บงาน ใช้ TERM ก่อนเสมอ Kubernetes ก็ทำตามลำดับนี้
- exit code `0` คือสำเร็จ ค่าอื่นคือล้มเหลว CI/CD ทั้งหมดตัดสินจากค่านี้
- `137` มักหมายถึงถูก SIGKILL (128+9) ซึ่งบ่อยครั้งคือหน่วยความจำเกิน

## 1.3 systemd

ให้ระบบดูแล service แทนการเปิดทิ้งไว้ใน terminal

```ini
# /etc/systemd/system/demo.service
[Unit]
Description=Demo web service
After=network-online.target
Wants=network-online.target

[Service]
User=demo
WorkingDirectory=/opt/demo
ExecStart=/usr/bin/python3 -m http.server 8080
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now demo
systemctl status demo
journalctl -u demo -f
```

## 1.4 Shell script ที่เชื่อถือได้

```bash
#!/usr/bin/env bash
set -euo pipefail

threshold="${1:-80}"
status=0

while read -r usage mount; do
  if (( ${usage%\%} >= threshold )); then
    echo "WARN: ${mount} ใช้ไป ${usage}" >&2
    status=1
  fi
done < <(df --output=pcent,target -x tmpfs -x devtmpfs | tail -n +2)

exit "$status"
```

- `-e` หยุดเมื่อคำสั่งล้มเหลว, `-u` ฟ้องเมื่อใช้ตัวแปรที่ไม่มีค่า, `pipefail` จับความล้มเหลวกลาง pipe
- ครอบตัวแปรด้วย `"..."` เสมอ
- ตรวจด้วย [ShellCheck](https://www.shellcheck.net/) ทุกครั้ง
- เมื่อต้องใช้โครงสร้างข้อมูลซับซ้อนหรือเรียก API หลายตัว ให้ย้ายไป Python (บท 3)

## 1.5 ลำดับการไล่ปัญหาเครื่องช้า

| ตรวจ | คำสั่ง | ดูอะไร |
|---|---|---|
| ภาพรวม | `uptime`, `top` | load เทียบกับจำนวน CPU, process ที่กินสูง |
| Memory | `free -h` | คอลัมน์ `available` ไม่ใช่ `free` |
| Disk | `df -h`, `df -i` | พื้นที่เต็ม หรือ **inode** เต็ม |
| Disk I/O | `iostat -xz 1` | เวลารอและความอิ่มตัว |
| Log | `journalctl -p err -b` | error ตั้งแต่ boot, OOM killer |

## Lab

1. สร้าง user `demo` ที่ไม่มีสิทธิ์ sudo แล้วรัน service ในหัวข้อ 1.3 ด้วย user นี้
2. ใช้ `kill -9` กับ process ของ service แล้วดูว่า systemd เปิดกลับมาหรือไม่
3. ตั้งให้ script ในหัวข้อ 1.4 รันทุกชั่วโมงด้วย systemd timer
4. **ทำให้พัง:** เปลี่ยน owner ของ `/opt/demo` เป็น root และสิทธิ์เป็น `700` แล้วหาสาเหตุจาก `journalctl` อย่างเดียว

**ผ่านเมื่อ** reboot เครื่องแล้ว service กลับมาเอง

## เช็กความเข้าใจ

1. `SIGTERM` กับ `SIGKILL` ต่างกันอย่างไร
2. `df -h` บอกว่ายังมีที่ว่าง แต่สร้างไฟล์ไม่ได้ เป็นเพราะอะไรได้บ้าง
3. `set -o pipefail` ป้องกันปัญหาแบบไหน

<details><summary>เฉลย</summary>

1. TERM ให้ process จัดการปิดตัวเองได้ KILL ปิดทันทีโดย process ดักไม่ได้
2. inode เต็ม (`df -i`), ไม่มีสิทธิ์, filesystem เป็น read-only หรือติด quota
3. `false | true` ปกติถือว่าสำเร็จ เพราะดูแค่คำสั่งสุดท้าย เมื่อเปิด pipefail จะถือว่าล้มเหลว
</details>

## แหล่งเรียน

- [MIT Missing Semester 2026](https://missing.csail.mit.edu/2026/): เรียน Introduction to the Shell และ Command-line Environment ฟรี มีวิดีโอ
- [The Linux Command Line](https://linuxcommand.org/tlcl.php): หนังสือฟรีสำหรับผู้เริ่มต้น
- `man systemd.service`, `man bash`

[← ก่อนหน้า](00-foundations.md) · [ถัดไป: Networking →](02-networking.md)
