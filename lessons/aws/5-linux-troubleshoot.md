# 6.5 Linux บน EC2 และ "เข้าไม่ได้" 8 สาเหตุ

**จบตอนนี้ทำได้:** รับเรื่อง "เว็บเข้าไม่ได้" แล้วหาสาเหตุเจอภายในไม่กี่นาที โดยพิสูจน์ทุกขั้น ไม่เดา

คำสั่ง systemd และลำดับดูเครื่องช้าอยู่ใน[บท 1](../01-linux.md) ตอนนี้เพิ่มเฉพาะส่วนที่มีบน EC2

## ของที่ต้องดูบนเครื่อง

| อยากรู้ | คำสั่ง |
|---|---|
| ติดตั้งเสร็จหรือยัง พังไหม | `cloud-init status --long` |
| user data พังบรรทัดไหน | `sudo tail -50 /var/log/cloud-init-output.log` |
| service ไหนล้ม | `systemctl --failed` |
| log ของ service | `journalctl -u docker --since "10 min ago"` |
| ใครฟัง port ไหน ที่ address ไหน | `sudo ss -tlnp` |
| disk เต็มไหม | `df -h /` และ `sudo du -xh --max-depth=2 / \| sort -h \| tail` |
| เคยถูกฆ่าเพราะ RAM หมดไหม | `journalctl -k \| grep -i "out of memory"` |

**เข้าเครื่องไม่ได้เลย** ดูจากข้างนอกได้

```bash
aws ec2 describe-instance-status --instance-ids i-0123456789abcdef0 \
  --query 'InstanceStatuses[].[InstanceState.Name,SystemStatus.Status,InstanceStatus.Status]' --output text
aws ec2 get-console-output --instance-id i-0123456789abcdef0 --latest --output text | tail -50
```

- **SystemStatus** พัง = ฝั่ง AWS ให้ stop แล้ว start เพื่อย้ายเครื่องจริง
- **InstanceStatus** พัง = ฝั่งเรา เช่น OS ไม่ขึ้น disk เต็ม ตั้ง network ผิด

### Disk เต็ม: ขยายโดยไม่ปิดเครื่อง

```bash
aws ec2 modify-volume --volume-id vol-0123456789abcdef0 --size 16   # จากเครื่องเรา
sudo growpart /dev/nvme0n1 1                                        # ในเครื่อง: ขยาย partition
sudo xfs_growfs -d /                                                # ขยาย filesystem
```

ครบสามชั้นจึงเห็นพื้นที่เพิ่ม ใช้ `lsblk` ยืนยันชื่อ disk ก่อน ขยายแล้ว **ลดกลับไม่ได้** ถ้าสาเหตุคือ log หรือ image เก่า ให้แก้ตรงนั้นก่อน

## วิธีคิด: อาการบอกชั้น

```mermaid
flowchart TD
  A[เว็บเข้าไม่ได้] --> B{ชื่อหรือ IP ถูกตัวไหม}
  B -- ไม่ --> B1[DNS เก่า หรือ IP เปลี่ยนหลัง stop]
  B -- ใช่ --> C{curl ได้อะไร}
  C -- timed out --> D[packet หายกลางทาง<br/>route, SG, NACL]
  C -- refused --> E[ถึงเครื่องแล้ว แต่ไม่มีใครรับ<br/>แอปดับ หรือฟังผิด address]
  C -- 4xx, 5xx --> F[network ดีแล้ว<br/>ไปดู log ของแอป]
```

**จำประโยคนี้: timeout คือ network, refused คือเครื่อง, 5xx คือแอป** ใช้ได้เกือบทุกครั้ง ข้อยกเว้นคือ firewall ใน OS ซึ่งทำให้เกิดได้ทั้งสองแบบ

ถามอีกข้อเสมอ: **Session Manager ยังเข้าได้ไหม** ถ้าได้ แปลว่าขาออกของเครื่องยังดี ปัญหาอยู่ที่ขาเข้า ถ้าไม่ได้ ให้สงสัยสิ่งที่กระทบทั้งเครื่อง

## ฝึก: 8 สาเหตุ

ใช้เครื่องจาก `up.sh` รอให้ `curl` ได้ก่อน แล้ว

```bash
./fault.sh break random   # สุ่มทำให้พังหนึ่งอย่าง
./fault.sh reveal         # ยอมแพ้ ขอดูเลขข้อ
./fault.sh fix            # ซ่อม
```

**กติกา:** จดสี่บรรทัดทุกครั้ง *อาการ → สมมติฐาน → คำสั่งที่พิสูจน์ → ผล* ห้ามแก้ก่อนพิสูจน์ จับเวลาด้วย

ข้อ 5 และ 6 รอราว 10 วินาทีให้คำสั่งไปถึงเครื่อง ส่วนการเปิดเครื่องใหม่ในข้อ 8 ใช้เวลาประมาณหนึ่งนาที

### ชุดคำสั่งพิสูจน์

```bash
I=i-0123456789abcdef0   # เปลี่ยนเป็นของเรา
read -r IP SUBNET SG VPC <<< "$(aws ec2 describe-instances --instance-ids "$I" --output text \
  --query 'Reservations[0].Instances[0].[PublicIpAddress,SubnetId,NetworkInterfaces[0].Groups[0].GroupId,VpcId]')"

curl -m 5 -v "http://$IP/healthz"                                              # อาการ
curl -s https://checkip.amazonaws.com                                          # IP ของเราตอนนี้
aws ec2 describe-route-tables --filters "Name=association.subnet-id,Values=$SUBNET" \
  --query 'RouteTables[].Routes[].[DestinationCidrBlock,GatewayId,State]' --output table
aws ec2 describe-security-groups --group-ids "$SG" \
  --query 'SecurityGroups[0].{in:IpPermissions,out:IpPermissionsEgress}'
aws ec2 describe-network-acls --filters "Name=association.subnet-id,Values=$SUBNET" \
  --query 'NetworkAcls[].Entries[].[Egress,RuleNumber,RuleAction,PortRange.From,PortRange.To]' --output table
aws ssm describe-instance-information --query 'InstanceInformationList[].[InstanceId,PingStatus]' --output text
```

ในเครื่อง:

```bash
sudo docker ps -a
sudo ss -tlnp
curl -m 5 http://127.0.0.1/healthz
```

### เฉลย เปิดหลังลองเองแล้ว

<details><summary>ตาราง 8 สาเหตุ</summary>

| # | สาเหตุ | `curl` | Session Manager | หลักฐาน |
|---|---|---|---|---|
| 1 | ไม่มี route ไป IGW | timeout | เข้าไม่ได้ | route table เหลือแค่ `local` |
| 2 | SG ไม่เปิด port 80 ให้เรา | timeout | ได้ | `in` ว่าง หรือ IP ไม่ตรงกับ `checkip` |
| 3 | NACL ห้ามขาเข้า 80 | timeout | ได้ | SG ถูกต้อง แต่ NACL มี `deny` เลข 50 ฝั่ง `False` |
| 4 | SG ไม่มีกฎขาออก | **ได้ปกติ** | เข้าไม่ได้ | `out` ว่าง |
| 5 | แอปดับ | refused | ได้ | `docker ps -a` เห็น `Exited` |
| 6 | แอปฟังแค่ `127.0.0.1` | refused | ได้ | `ss` เห็น `127.0.0.1:80` และ curl ในเครื่องได้ |
| 7 | NACL ห้ามขาออก ephemeral port | timeout | ได้ | NACL มี `deny` 1024–65535 ฝั่ง `True` |
| 8 | stop แล้ว start ทำให้ IP เปลี่ยน | timeout ที่ IP เก่า | ได้ | `PublicIpAddress` ไม่ตรงกับที่ใช้ |

**ข้อสังเกต**

- **ข้อ 2 เจอบ่อยมากตอนเรียน** โดยเฉพาะเมื่อ IP ที่บ้านเปลี่ยน
- **ข้อ 4** พิสูจน์ว่า SG จำการเชื่อมต่อ ผู้ใช้ไม่รู้สึกอะไร แต่เครื่องอัปเดต package ไม่ได้ ระบบที่ "ปกติ" จึงอาจพังอยู่
- **ข้อ 3 กับ 7** อาการเหมือนกัน แยกได้ในเครื่องด้วย `sudo dnf install -y tcpdump` แล้ว `sudo tcpdump -ni any port 80` ข้อ 3 ไม่เห็น packet เลย ข้อ 7 เห็นคำขอเข้ามาและคำตอบพยายามออก
- **ข้อ 8** อย่ายิง IP เก่าต่อ ตอนนี้อาจเป็นเครื่องของคนอื่น
- หลังแก้ SG การเชื่อมต่อที่เปิดค้างอยู่ **อาจไม่ถูกตัดทันที** จึงต้องทดสอบด้วยการเชื่อมต่อใหม่เสมอ ([Connection tracking](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/security-group-connection-tracking.html)) session เดิมที่ยังพิมพ์ได้ไม่ได้แปลว่าเข้าใหม่ได้

</details>

### สาเหตุอื่นที่ script ไม่ได้จำลอง

| อาการ | มักเป็น |
|---|---|
| `running` แล้วแต่ refused ในนาทีแรก ๆ | user data ยังไม่เสร็จ หรือพังกลางทาง |
| SSH: `Permission denied (publickey)` | กุญแจผิด หรือชื่อผู้ใช้ผิด |
| SSH: `UNPROTECTED PRIVATE KEY FILE` | `chmod 400` |
| Session Manager ไม่เห็นเครื่อง ทั้งที่ network ดี | ไม่มี IAM role หรือเพิ่งติด role ให้รอหรือ restart agent |
| เข้าได้บ้างไม่ได้บ้าง | มีหลายเครื่องและบางเครื่องเสีย หรือทรัพยากรหมด |

**Reachability Analyzer** ของ AWS ตรวจเส้นทางให้อัตโนมัติ คิดเงินต่อครั้ง ราว $0.10 ([VPC pricing](https://aws.amazon.com/vpc/pricing/)) มันตรวจการตั้งค่า ไม่ได้ส่ง packet จริง จึงไม่เห็นข้อ 5 และ 6 ฝึกไล่มือให้เป็นก่อน

## Lab

1. ทำครบ 8 ข้อแบบ `random` จนเจอทุกข้อ เก็บบันทึกไว้เป็นตัวอย่างตอนสัมภาษณ์
2. รอบสอง ตั้งเป้าไม่เกิน 5 นาทีต่อข้อ
3. เขียน **runbook** หนึ่งหน้าของตัวเอง เรียงลำดับที่จะตรวจเมื่อมีคนแจ้งว่า "เว็บเข้าไม่ได้"
4. **ลบทุกอย่าง** และตรวจของค้าง

   ```bash
   ./down.sh
   ```

   script จะเรียก `leftovers.sh` ให้ตอนท้าย เปิดหน้า Billing ดูอีกครั้งในวันถัดไป

## เช็กความเข้าใจ

1. `curl` ได้ timeout แต่ Session Manager เข้าได้ ตัดสาเหตุอะไรออกได้
2. `curl` ในเครื่องได้ จากข้างนอก refused ดูอะไรก่อน
3. เครื่อง `running` แต่ InstanceStatus เป็น `impaired` ใครต้องแก้

<details><summary>เฉลย</summary>

1. route ไป IGW และกฎขาออกของ SG เพราะเครื่องยังโทรออกได้ เหลือ SG ขาเข้า NACL และ IP ผิดตัว
2. `ss -tlnp` ว่าฟังที่ `127.0.0.1` หรือ `0.0.0.0`
3. เรา เริ่มจาก console output
</details>

[← 6.4](4-ec2.md) · [สอบจบบท 6](../06-cloud.md#สอบจบบท) · [ถัดไป: บท 7 IaC →](../07-iac.md)
