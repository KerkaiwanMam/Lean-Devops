# 6.7 EBS, EFS หรือ S3

**จบตอนนี้ทำได้:** เลือกที่เก็บได้จากคำถามสามข้อ และรู้ว่าข้อมูลรอดหรือไม่เมื่อเครื่องหรือ AZ ล่ม

## สามแบบ

| | **EBS** | **EFS** | **S3** |
|---|---|---|---|
| เหมือนกับ | disk ในเครื่อง | folder แชร์ในออฟฟิศ | โกดังฝากของ |
| แบบ | block | file (NFS) | object ผ่าน HTTP |
| ใครใช้ได้ | โดยปกติ 1 เครื่อง | หลายเครื่องพร้อมกัน | ใครก็ได้ที่มีสิทธิ์ |
| อยู่ที่ไหน | AZ เดียว (ค่าเริ่มต้น) | หลาย AZ | หลาย AZ ยกเว้นคลาส One Zone |
| ขนาด | จองไว้ก่อน จ่ายเต็ม | ยืดเอง จ่ายตามใช้ | ไม่จำกัด จ่ายตามใช้ |
| ใช้กับ | OS, database | ไฟล์ที่หลายเครื่องต้องเห็นร่วมกัน | รูป, backup, log, เว็บ static |

## ถามสามข้อ

```mermaid
flowchart TD
  A{แอปใหม่ เขียนโค้ดเรียก API ได้ไหม} -- ได้ --> S3
  A -- ไม่ ต้องเป็น path ปกติ --> B{หลายเครื่องต้องเขียนร่วมกันไหม}
  B -- ใช่ --> EFS
  B -- ไม่ --> C{เป็น database ไหม}
  C -- ใช่ --> D[RDS ก่อน ถ้าไม่ได้จริงค่อย EBS]
  C -- ไม่ --> EBS
```

**เลือก S3 ก่อนเสมอถ้าทำได้** เพราะทำให้เครื่องไม่เก็บอะไร จึงลบและสร้างใหม่ได้ตลอด ซึ่งเป็นเงื่อนไขของ Auto Scaling ในตอน 6.10 ถ้าข้อมูลอยู่ใน S3 แล้วแต่โปรแกรมต้องการ path แบบไฟล์ AWS มี **S3 Files** ให้พิจารณา ([คู่มือเลือก storage](https://docs.aws.amazon.com/decision-guides/latest/decision-guides/choosing-aws-storage-service.html))

## EBS ที่ต้องรู้

- **`gp3`** คือค่าเริ่มต้นที่ดี ได้ 3,000 IOPS และ 125 MB/s ทุกขนาด ซื้อเพิ่มแยกได้ ([gp3](https://aws.amazon.com/ebs/general-purpose/)) **IOPS** คือจำนวนครั้งอ่านเขียนต่อวินาที ส่วน **throughput** คือปริมาณต่อวินาที
- **EBS แบบปกติอยู่ AZ เดียว** จะย้ายเครื่องไปอีก AZ ต้องทำ snapshot แล้วสร้าง disk ใหม่ที่นั่น
- **Multi-AZ volume** เปิดตัวพฤศจิกายน 2026 คัดลอกไปอีก AZ ให้ตลอด และสลับได้ด้วย API หนึ่งครั้ง ฝั่งสำรองใช้อ่านไม่ได้จนกว่าจะสลับ ([ประกาศ](https://aws.amazon.com/about-aws/whats-new/2026/11/ebs-multi-az-volumes/)) ตำราและข้อสอบเก่าจะยังบอกว่า EBS อยู่ได้ AZ เดียว
- ขยายขณะใช้งานได้ ลดไม่ได้ ขั้นตอนสามชั้นอยู่ใน [6.5](5-linux-troubleshoot.md#disk-เต็ม-ขยายโดยไม่ปิดเครื่อง)

### Snapshot

**Snapshot** คือภาพของ disk ณ เวลาหนึ่ง ครั้งแรกเก็บทั้งหมด ครั้งต่อไปเก็บเฉพาะส่วนที่เปลี่ยน ลบ snapshot กลางทางได้โดยตัวอื่นไม่เสีย ([How snapshots work](https://docs.aws.amazon.com/ebs/latest/userguide/how_snapshots_work.html))

```bash
V=vol-0123456789abcdef0
S=$(aws ec2 create-snapshot --volume-id "$V" --description "before upgrade" --query SnapshotId --output text)
aws ec2 wait snapshot-completed --snapshot-ids "$S"
aws ec2 create-volume --snapshot-id "$S" --availability-zone ap-southeast-1b --volume-type gp3
```

- snapshot ระหว่างที่ database กำลังเขียน เหมือนถอดปลั๊ก กู้ได้ถ้า database ทนไฟดับได้ แต่ **backup ของ database เองดีกว่า**
- ตั้งให้ทำและลบเองด้วย Data Lifecycle Manager หรือ AWS Backup
- **snapshot ที่ไม่เคยลองกู้ ถือว่ายังไม่มี backup**

## EFS ที่ต้องรู้

- สร้าง **mount target** ได้ AZ ละหนึ่งจุด และ security group ของมันต้องรับ **port 2049** จากกลุ่มของแอป ([Mount targets](https://docs.aws.amazon.com/efs/latest/ug/accessing-fs.html)) mount แล้วค้าง = เกือบทุกครั้งคือ security group
- แต่ละคำสั่งวิ่งผ่าน network จึงช้ากับไฟล์เล็กจำนวนมาก เช่น `node_modules` และไม่เหมาะกับ database
- ใช้เมื่อย้ายแอปเก่าที่เขียนไฟล์ลง path ตรง ๆ และต้องมีหลายเครื่อง

## ข้อมูลรอดไหม

| เหตุการณ์ | disk แบบ instance store | EBS | EFS | S3 |
|---|---|---|---|---|
| reboot | รอด | รอด | รอด | รอด |
| stop / start | **หาย** | รอด | รอด | รอด |
| terminate | หาย | ตาม `DeleteOnTermination` | รอด | รอด |
| AZ ล่ม | หาย | ใช้ไม่ได้จนกว่า AZ กลับ เว้นแต่เป็น Multi-AZ | รอด | รอด |
| คนลบผิด | หาย | หาย ต้องมี snapshot | หาย ต้องมี backup | รอดถ้าเปิด versioning |

แถวสุดท้ายสำคัญที่สุด **ความทนทานของระบบไม่ได้ช่วยเมื่อคนสั่งลบ**

## Lab

ใช้เครื่องจาก `labs/aws/up.sh` ค่าใช้จ่ายเพิ่มจากเดิมเล็กน้อย

1. ในเครื่อง เขียนไฟล์ `/home/ssm-user/note.txt` แล้วสร้าง snapshot ของ volume
2. ลบไฟล์นั้น สร้าง volume จาก snapshot ใน AZ เดียวกัน แล้ว attach เป็น `/dev/sdf`
3. หา disk ด้วย `lsblk -f` แล้ว mount แบบอ่านอย่างเดียว

   ```bash
   sudo mkdir -p /mnt/old
   sudo mount -o ro,nouuid /dev/nvme1n1p1 /mnt/old
   ```

   `nouuid` จำเป็นเพราะ XFS ไม่ยอม mount สอง disk ที่มีรหัสเดียวกัน
4. **ทำให้พัง:** สร้าง volume ใน AZ อื่นแล้วลอง attach อ่าน error
5. ลบ volume และ snapshot ที่สร้างเอง **`down.sh` ไม่ลบสองอย่างนี้ให้** แล้วยืนยันด้วย `leftovers.sh`

## เช็กความเข้าใจ

1. เว็บ 4 เครื่องให้ผู้ใช้ upload รูป เก็บที่ไหน
2. ทำไมลบ EC2 แล้วยังมีบิลของ EBS
3. mount EFS แล้วค้างไม่มี error ดูอะไรก่อน

<details><summary>เฉลย</summary>

1. S3 เครื่องไม่ต้องเก็บอะไร เพิ่มลดเครื่องได้
2. volume ที่ต่อเพิ่มหรือที่ไม่ได้ตั้ง `DeleteOnTermination` และ snapshot ยังอยู่
3. security group ของ mount target ว่ารับ 2049 จากเครื่องหรือไม่
</details>

[← 6.6](6-s3.md) · [ถัดไป: 6.8 Database →](8-database.md)
