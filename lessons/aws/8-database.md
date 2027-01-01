# 6.8 Database: ล่มแล้วรอด ลบผิดแล้วกู้ได้

**จบตอนนี้ทำได้:** แยก Multi-AZ, read replica และ backup ออกจากกัน เลือก database ได้ และกู้ข้อมูลย้อนเวลาด้วยมือตัวเอง

## สามอย่างที่คนสับสนที่สุด

| | แก้ปัญหาอะไร | ไม่ช่วยเรื่อง |
|---|---|---|
| **Multi-AZ** | เครื่องหรือ AZ ล่ม | คนลบผิด, อ่านช้า |
| **Read replica** | อ่านหนักเกินไป | คนลบผิด, เขียนช้า |
| **Backup** | คนลบผิด, ข้อมูลเสีย | ระบบล่มสั้น ๆ |

`DROP TABLE` บนตัวหลักถูกทำซ้ำไปยังสำเนาภายในเสี้ยววินาที **สำเนาไม่ใช่ backup** lab ข้างล่างจะให้เห็นกับตา

## RDS

**RDS** คือ database ที่ AWS ดูแลเครื่อง OS, patch และ backup ให้ เราดูแล schema, query, สิทธิ์ และขนาด

### แบบการวาง

| | ฝั่งสำรอง | อ่านจากสำรอง | สลับเมื่อล่ม |
|---|---|---|---|
| **Single-AZ** | ไม่มี | – | ไม่มี ต้องรอหรือกู้ |
| **Multi-AZ instance** | 1 คัดลอกแบบรอ (synchronous) | **ไม่ได้** | เอง โดยทั่วไป 60–120 วินาที |
| **Multi-AZ cluster** | 2 | ได้ | เอง โดยทั่วไปไม่เกิน 35 วินาที |
| **Read replica** | กี่ตัวก็ได้ คัดลอกตามหลัง (asynchronous) | ได้ อาจเก่ากว่าตัวหลัก | **คนต้องสั่งเลื่อนขั้นเอง** |

ที่มา: [Multi-AZ failover](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Concepts.MultiAZ.Failover.html), [Multi-AZ cluster failover](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/multi-az-db-clusters-concepts-failover.html)

**ตอนสลับเกิดอะไร:** ชื่อ endpoint เดิมชี้ไปเครื่องใหม่ผ่าน DNS การเชื่อมต่อเก่าขาดทั้งหมด แอปจึงต้อง **ต่อใหม่เอง** และไม่จำ IP นาน AWS แนะนำ TTL ต่ำกว่า 30 วินาที ([Best practices](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/CHAP_BestPractices.html)) แอปที่ไม่ต่อใหม่จะล่มยาวทั้งที่ database กลับมาแล้ว

### Backup และ point-in-time recovery

- RDS เก็บภาพรายวันบวกบันทึกการเปลี่ยนแปลง จึงย้อนไป **วินาทีไหนก็ได้** ในช่วงที่เก็บ (สูงสุด 35 วัน) จนถึงราว 5 นาทีล่าสุด
- **การกู้สร้างเครื่องใหม่เสมอ** ไม่ทับของเดิม endpoint จึงเปลี่ยน แอปต้องชี้ไปที่ใหม่ หรือคัดลอกเฉพาะตารางที่หายกลับมา
- **RPO** = ยอมให้ข้อมูลหายได้กี่นาที **RTO** = ยอมให้ระบบหยุดได้นานแค่ไหน สองตัวเลขนี้ตัดสินว่าต้องจ่ายเท่าไร

### ตั้งค่าที่ต้องถูกตั้งแต่แรก

- [ ] private subnet, ไม่มี public access, SG รับเฉพาะจากแอป
- [ ] เปิด encryption **ตั้งแต่สร้าง** เปิดทีหลังต้องกู้ผ่าน snapshot ไปเครื่องใหม่
- [ ] เก็บ backup อย่างน้อย 7 วัน และเปิด deletion protection ใน production
- [ ] รหัสผ่านอยู่ใน Secrets Manager (`--manage-master-user-password`) ไม่อยู่ในโค้ด
- [ ] มี connection pool โดยเฉพาะเมื่อแอปมีหลายเครื่อง เพราะแต่ละเครื่องเปิดของตัวเอง

> **หยุด RDS แล้วลืม:** มันเปิดเองอีกครั้งหลัง 7 วัน และระหว่างหยุดยังคิดค่า disk กับ backup ([Stopping RDS](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_StopInstance.html)) สำหรับการเรียนให้ **ลบ** ไม่ใช่หยุด

## RDS, DynamoDB หรือ ElastiCache

| | RDS / Aurora | DynamoDB | ElastiCache |
|---|---|---|---|
| แบบ | ตารางสัมพันธ์ SQL | key-value | เก็บใน memory (Valkey, Redis OSS) |
| เด่น | `JOIN`, transaction, ถามอะไรก็ได้ | โตได้มากโดยไม่ต้องดูแลเครื่อง | เร็วมาก |
| ต้องรู้ก่อน | schema | **จะถามข้อมูลด้วยอะไรบ้าง** | ข้อมูลหายได้ไหม |
| เริ่มด้วย | ใช่ เป็นค่าเริ่มต้นที่ดี | เมื่อรูปแบบการถามแน่นอนและปริมาณสูง | เมื่อวัดแล้วว่าอ่านซ้ำเยอะ |

- **Partition key** ของ DynamoDB ต้องกระจาย เช่น `user_id` ถ้าใช้ `วันที่` ทุกคนเขียนลงช่องเดียวกัน เรียกว่า **hot partition** แล้วโดนจำกัดความเร็ว ([Partition keys](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/bp-partition-key-uniform-load.html))
- **Cache** ใช้แบบ *lazy loading*: หาใน cache ก่อน ไม่เจอค่อยถาม database แล้วเก็บไว้พร้อมวันหมดอายุ แอปต้องยังทำงานได้ (ช้าลง) เมื่อ cache ว่าง

## Lab 1: กู้ตารางที่ถูกลบ ในเครื่อง ไม่เสียเงิน

จำลองด้วย PostgreSQL ใน Docker ใช้หลักการเดียวกับ RDS: ภาพเต็มหนึ่งชุด + บันทึกการเปลี่ยนแปลง (**WAL**)

```bash
cd labs/database
./drill.sh
```

ผลจากที่ผมรัน:

```text
▶ มีคนรัน DROP TABLE ผิดเครื่อง
primary: ไม่มีตารางแล้ว   replica: ไม่มีตารางแล้ว   ← replica ไม่ใช่ backup

▶ ทางที่ 1: กู้จาก pg_dump เมื่อเช้า
ได้ 1000 แถว หายไป 500 แถว

▶ ทางที่ 2: point-in-time recovery
ได้ 1500 แถว
```

อ่าน [`drill.sh`](../../labs/database/drill.sh) แล้วตอบให้ได้ว่า ทำไมทางที่ 2 ได้ครบ

1. ทำซ้ำด้วยมือทีละคำสั่ง โดยไม่ดูไฟล์ จับเวลา นั่นคือ RTO ของคุณ
2. **ทำให้พัง:** หลังรันจบ เก็บ database ไว้ แล้วลองกู้โดยลบไฟล์ WAL ท่อนกลางออกหนึ่งไฟล์ก่อน ดูว่ากู้ได้ถึงไหน
3. ลบ: `./drill.sh down`

## Lab 2: RDS จริง (ไม่บังคับ มีค่าใช้จ่าย)

Free plan ใช้ `db.t4g.micro` แบบ Single-AZ ได้ แต่ Multi-AZ และ read replica ไม่ได้ ([RDS Free Tier](https://aws.amazon.com/rds/free/)) ตัวอย่างนี้วางใน default VPC

```bash
aws rds create-db-instance --db-instance-identifier lean-devops-db \
  --engine postgres --db-instance-class db.t4g.micro --allocated-storage 20 --storage-type gp3 \
  --master-username app --manage-master-user-password --storage-encrypted \
  --no-publicly-accessible --backup-retention-period 1
aws rds wait db-instance-available --db-instance-identifier lean-devops-db

aws rds restore-db-instance-to-point-in-time --source-db-instance-identifier lean-devops-db \
  --target-db-instance-identifier lean-devops-db-restored --use-latest-restorable-time
```

จับเวลาตั้งแต่สั่งกู้จนใช้ได้ แล้ว **ลบทั้งสองเครื่องทันที**

```bash
for db in lean-devops-db lean-devops-db-restored; do
  aws rds delete-db-instance --db-instance-identifier "$db" --skip-final-snapshot --delete-automated-backups
done
```

`--skip-final-snapshot` ใช้กับของทดลองเท่านั้น **ห้ามใช้ใน production**

## เช็กความเข้าใจ

1. ทีมบอก "เรามี Multi-AZ แล้ว ไม่ต้องมี backup" ตอบอย่างไร
2. ผู้ใช้สร้างโพสต์แล้วเปิดดูทันทีไม่เจอ รออีกวินาทีเจอ เพราะอะไร
3. failover เสร็จใน 90 วินาที แต่แอปล่ม 20 นาที เพราะอะไร

<details><summary>เฉลย</summary>

1. Multi-AZ คัดลอกความผิดพลาดไปด้วย ลบผิดหายทั้งสองฝั่ง
2. อ่านจาก read replica ที่ตามไม่ทัน ให้อ่านข้อมูลที่เพิ่งเขียนจากตัวหลัก
3. แอปไม่ต่อใหม่ หรือจำ IP เดิมไว้
</details>

[← 6.7](7-ebs-efs.md) · [ถัดไป: 6.9 Load balancing →](9-load-balancing.md)
