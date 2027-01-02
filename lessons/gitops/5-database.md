# 9.5 ลำดับงาน และการเปลี่ยน database โดยไม่หยุดระบบ

**จบตอนนี้ทำได้:** สั่งให้ migration รันก่อนแอป และเปลี่ยนชื่อ column ระหว่างมีคนใช้โดยพลาด 0 ครั้ง

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [9.4](4-rollback.md), [8.6 Job](../k8s/6-storage-jobs.md)

ย้อน image ใช้ 2 วินาที ย้อน database ไม่ได้ ตอนนี้จึงเป็นตอนที่ต้องทำเองจริง ๆ

## 1. sync มีลำดับได้

ปกติ Argo CD ส่งทุกอย่างไปพร้อมกัน เรียงตามชนิด เมื่อต้องการลำดับ มีเครื่องมือสองอย่าง

**Wave** เลขน้อยไปก่อน และรอให้พร้อมก่อนขึ้น wave ถัดไป ค่าเริ่มต้นคือ 0

```yaml
metadata:
  annotations: { argocd.argoproj.io/sync-wave: "-2" }
```

**Hook** งานที่รันตอน sync ส่วนใหญ่เป็น Job

| Hook | รันเมื่อ | ใช้กับ |
|---|---|---|
| `PreSync` | ก่อนทุกอย่าง พลาดแล้วหยุดทั้งหมด | migration เมื่อ database อยู่นอกแอป |
| `Sync` | พร้อมของอื่น ตาม wave | migration เมื่อ database อยู่ในแอปเดียวกัน |
| `PostSync` | หลังทุกอย่าง Healthy | smoke test, แจ้งเตือน |
| `SyncFail` | เมื่อ sync พลาด | เก็บกวาด |

ระบบ `orders` ของเราเรียงแบบนี้

```mermaid
flowchart LR
  W2["wave -2<br/>Secret, ConfigMap, database"] -->|รอ Healthy| W1["wave -1<br/>Job migrate"]
  W1 -->|รอสำเร็จ| W0["wave 0<br/>แอปเวอร์ชันใหม่"]
```

> **กับดัก: PreSync กับ sync ครั้งแรก** เราเริ่มด้วย `PreSync` ตามที่หลายบทความแนะนำ แล้วติดตั้งครั้งแรกไม่ได้ เพราะ Job รันก่อน database ถูกสร้าง ถ้า database อยู่ในแอปเดียวกันต้องใช้ hook แบบ `Sync` กับ wave ถ้าใช้ RDS ซึ่งมีอยู่ก่อนแล้ว `PreSync` ใช้ได้

> **กับดัก: ล็อกกันเอง** Job อยู่ wave -1 แต่ใช้ Secret ที่อยู่ wave 0 Argo CD รอ Job จบก่อนจะสร้าง Secret ส่วน Job รอ Secret ไม่มีใครขยับ **ของที่ถูกใช้ต้องอยู่ wave ก่อนคนใช้** เป็นโจทย์ซ่อมข้อ 9

## 2. Job ที่รันซ้ำได้

[`migrate.yaml`](../../labs/gitops/config/orders/migrate.yaml) รันทุก sync จึงต้องจำว่าอะไรทำไปแล้ว

```bash
for file in /sql/*.sql; do
  name=$(basename "$file" .sql)
  # ถ้ามีชื่อนี้ใน schema_migrations แล้ว ข้าม
  run --single-transaction -f "$file" -c "INSERT INTO schema_migrations (name) VALUES ('$name')"
done
```

SQL กับการจดว่าทำแล้วอยู่ใน transaction เดียวกัน พังกลางทางก็เหมือนไม่เคยทำ รอบหน้าลองใหม่ได้ โปรเจกต์จริงใช้เครื่องมือสำเร็จ เช่น Flyway, Alembic หรือคำสั่ง migrate ของ framework หลักการเดียวกัน

```yaml
metadata:
  annotations:
    argocd.argoproj.io/hook: Sync
    argocd.argoproj.io/sync-wave: "-1"
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation   # ลบ Job เก่าก่อนสร้างใหม่ log จึงยังอยู่ให้อ่าน
```

## 3. ทำแบบที่คนส่วนใหญ่ทำก่อน: พัง

เปิดระบบ

```bash
./orders-steps/apply.sh reset
```

แอปจำลอง 3 ตัวเขียนและอ่านตาราง `customers` ตลอดเวลา เราอยากเปลี่ยนชื่อ column `fullname` เป็น `name`

```sql
ALTER TABLE customers RENAME COLUMN fullname TO name;
```

commit เดียว มีทั้ง SQL และแอปที่ใช้ชื่อใหม่ ดูสมเหตุสมผล

```console
$ ./orders-steps/apply.sh rename
รัน   002_rename
commit fa322b4: เวอร์ชันเดิมสำเร็จ 108 ครั้ง พลาด 124 ครั้ง
```

**พลาดมากกว่าครึ่ง** ตั้งแต่วินาทีที่ชื่อเปลี่ยนจนแอปตัวเก่าตัวสุดท้ายถูกปิด ทุกคำสั่งของตัวเก่าผิด rolling update ช่วยไม่ได้ เพราะหลักของมันคือ**สองเวอร์ชันทำงานพร้อมกัน** แต่ database มีรูปเดียว

## 4. แล้วย้อนล่ะ: แย่กว่าเดิม

```bash
git -C work/config revert --no-edit HEAD && git -C work/config push
```

```console
Sync Status:        Synced to main (e909934)
Health Status:      Progressing

orders-778f595ccb-69gkp   1/1     Running        ← ตัวใหม่ ใช้ได้
orders-86f7ccddd4-w74p5   0/1     Running        ← ตัวที่ย้อนมา

[pod/orders-778f595ccb-69gkp/orders] OK
[pod/orders-86f7ccddd4-w74p5/orders] FAIL
```

Git ย้อน image กลับ แต่ไม่มีใครเปลี่ยนชื่อ column กลับ Pod ที่ย้อนมาจึงใช้ไม่ได้ โชคดีที่ readiness probe กันไว้ rollout ค้างและตัวใหม่ยังรับงาน แต่**ทางถอยหายไปแล้ว** เหลือทางเดียวคือแก้ไปข้างหน้า

## 5. Expand / contract

กติกาข้อเดียว: **database ต้องใช้ได้กับแอปทั้งเวอร์ชันที่กำลังรันและเวอร์ชันถัดไป ตลอดเวลา** จึงต้องแบ่งเป็นห้าครั้ง แต่ละครั้งคือ release ของตัวเอง

| ขั้น | database | แอปเขียน | แอปอ่าน | ย้อนได้ |
|---|---|---|---|---|
| 1 expand | เพิ่ม `name` (ว่างได้) `fullname` ว่างได้ | เก่า | เก่า | ✓ |
| 2 write both | – | **ทั้งสอง** | เก่า | ✓ |
| 3 read new | คัดลอกของเก่าที่ `name` ยังว่าง | ทั้งสอง | **ใหม่** | ✓ |
| 4 write new | – | **ใหม่อย่างเดียว** | ใหม่ | ✓ ถึงขั้น 3 |
| 5 contract | ลบ `fullname` | ใหม่ | ใหม่ | ✗ |

```bash
./orders-steps/apply.sh reset
for s in 1-expand 2-write-both 3-read-new 4-write-new 5-contract; do ./orders-steps/apply.sh $s; done
```

```console
commit 68af363: เวอร์ชันเดิมสำเร็จ 228 ครั้ง พลาด 0 ครั้ง
commit c295e2f: เวอร์ชันเดิมสำเร็จ 198 ครั้ง พลาด 0 ครั้ง
commit 786222e: เวอร์ชันเดิมสำเร็จ 228 ครั้ง พลาด 0 ครั้ง
commit c4dc8d9: เวอร์ชันเดิมสำเร็จ 198 ครั้ง พลาด 0 ครั้ง
commit 6d927ee: เวอร์ชันเดิมสำเร็จ 219 ครั้ง พลาด 0 ครั้ง
```

1,071 ครั้ง พลาด 0 และข้อมูลครบ: 1,271 แถว มี `name` ทุกแถว

**ทำไมข้ามขั้นไม่ได้** ลองคิดทีละคู่ที่รันพร้อมกัน

- รวม 1 กับ 2: **รวมได้** เพราะ wave บังคับให้ SQL เสร็จก่อนแอปใหม่ขึ้นเสมอ แยกไว้มีข้อดีคือย้อนได้ทีละอย่าง
- รวม 2 กับ 3: ระหว่างเปลี่ยน ตัวเก่ายังเขียนแค่ `fullname` แถวที่เพิ่มหลังคัดลอกเสร็จจะมี `name` ว่าง ตัวใหม่อ่านเจอค่าว่าง ไม่มี error ข้อมูลผิดเงียบ ๆ
- รวม 4 กับ 5: ตัวเก่ายังเขียน `fullname` ที่ถูกลบไปแล้ว พังแบบหัวข้อ 3

### เว้นระยะก่อนขั้น 5

หลังขั้น 5 ย้อนไม่ได้ รออย่างน้อยจนมั่นใจว่าจะไม่ถอย และตรวจว่าไม่มีใครอื่นใช้ column นี้ เช่น รายงานของทีมข้อมูล ขั้นนี้ช้าได้ ไม่มีใครเดือดร้อนจาก column ที่เกินมา

## 6. SQL ที่ล็อกทั้งตาราง

`ALTER TABLE` ขอล็อกตารางแบบเต็ม ตัวมันเองเร็ว แต่ถ้ามี query ยาวรันอยู่ มันจะรอ และ**ทุก query ที่มาทีหลังจะต่อคิวหลังมัน** ระบบหยุดทั้งที่คำสั่งยังไม่ได้ทำอะไร

```sql
SET lock_timeout = '2s';
ALTER TABLE customers ADD COLUMN name text, ALTER COLUMN fullname DROP NOT NULL;
```

รอเกิน 2 วินาทีให้ยอมแพ้แล้วลองใหม่ ดีกว่าให้ผู้ใช้รอด้วย

| ใน PostgreSQL | ตารางใหญ่ |
|---|---|
| เพิ่ม column ว่างได้ หรือมี default คงที่ | เร็ว |
| `CREATE INDEX` | หยุดการเขียน ใช้ `CREATE INDEX CONCURRENTLY` ซึ่งอยู่ใน transaction ไม่ได้ |
| เปลี่ยนชนิดข้อมูล | มักต้องเขียนใหม่ทั้งตาราง ใช้ expand/contract |
| `UPDATE` ทั้งตารางในครั้งเดียว | ล็อกนานและตารางบวม แบ่งทีละพันแถว |

ตัวอย่างของเราใช้ `UPDATE` ครั้งเดียวได้เพราะมีพันกว่าแถว ตารางล้านแถวต้องแบ่ง และควรทำนอก Job ของ sync

## 7. migration พัง แอปต้องไม่เปลี่ยน

ใส่ SQL ที่พิมพ์ชนิดผิด พร้อมแอปที่ใช้ column ใหม่

```console
Sync Status:        OutOfSync from main (77d9dea)
Health Status:      Healthy

psql:/sql/005_phone.sql:1: ERROR:  type "textt" does not exist

orders-778f595ccb-kfbq9   1/1     Running   0          21m
orders-778f595ccb-zh4wb   1/1     Running   0          21m
```

wave ทำงานตามหน้าที่: Job พัง wave 0 ไม่เริ่ม Pod เดิมอายุ 21 นาทียังทำงาน ผู้ใช้ไม่รู้ตัว จะรู้ได้จาก `OutOfSync` ที่ค้าง จึงต้องมีการแจ้งเตือน ([9.10](10-operate.md)) อ่านสาเหตุจาก `kubectl -n orders logs job/migrate`

## 8. สิ่งที่ตัวอย่างนี้ต่างจากของจริง

- database อยู่ใน cluster ระบบจริงมักใช้ RDS แล้ว migration เป็น `PreSync`
- "แอป" ของเราคือ `psql` วนลูป ไม่มี connection pool ไม่มี ORM ที่จำรายชื่อ column ไว้
- **สำรองข้อมูลก่อน migration ที่ลบของเสมอ** และเคยลองกู้แล้ว ([6.8](../aws/8-database.md))
- ใช้ผู้ใช้ database แยก: migration แก้ schema ได้ แอปแก้ไม่ได้ ใน lab ใช้ตัวเดียวกัน

## แบบฝึก

1. รัน `rename` แล้ว revert เอง หาทางทำให้ระบบกลับมาใช้ได้โดยไม่ลบข้อมูล
2. เขียนแผน expand/contract ของงานนี้: แยก `name` เป็น `first_name` กับ `last_name`
3. ทำ 5 ขั้นโดยสลับขั้น 2 กับ 3 แล้วหาแถวที่ข้อมูลหาย
4. เพิ่ม hook `PostSync` ที่ตรวจว่า `SELECT count(*) FROM customers WHERE name IS NULL` เป็น 0

<details><summary>แนวตอบ</summary>

1. แก้ไปข้างหน้า: เพิ่ม migration ใหม่ที่เปลี่ยนชื่อกลับ หรือเพิ่ม `fullname` คืนแล้วคัดลอก **อย่าแก้ไฟล์ SQL เก่า** มันถูกจดว่ารันแล้วจึงไม่รันอีก
2. เพิ่มสอง column → เขียนทั้งสามที่ → คัดลอกของเก่า (ต้องตกลงว่าชื่อที่มีคำเดียวทำอย่างไร) → อ่านจากที่ใหม่ → เลิกเขียน `name` → ลบ
3. หาแถวที่ `name IS NULL` จะเป็นแถวที่ถูกเพิ่มระหว่าง rollout ระบบไม่ขึ้น error
4. Job ต้องจบด้วย exit ไม่ใช่ 0 เมื่อพบ ระวังว่า PostSync พังแล้วแอปใหม่ขึ้นไปแล้ว มันบอก ไม่ได้กัน
</details>

## เช็กความเข้าใจ

1. rolling update ทำให้ deploy ไม่หยุดระบบ แล้วทำไมการเปลี่ยนชื่อ column ยังพัง
2. ขั้น 4 ย้อนไปขั้น 2 ได้ไหม
3. `git revert` ของ commit ที่มี migration ทำอะไรกับ schema
4. ทำไม Secret ต้องอยู่ wave ก่อน Job

<details><summary>เฉลย</summary>

1. ระหว่าง rollout มีสองเวอร์ชันพร้อมกัน แต่ database มีรูปเดียว ต้องเป็นรูปที่ใช้ได้ทั้งคู่
2. ไม่ได้ ขั้น 2 อ่านจาก `fullname` แต่แถวที่เพิ่มในขั้น 4 ไม่มีค่านี้
3. ไม่ทำอะไร ไฟล์หายจาก Git แต่สิ่งที่รันไปแล้วอยู่ใน database
4. Argo CD รอให้ wave ปัจจุบันเสร็จก่อนสร้าง wave ถัดไป ถ้า Secret มาทีหลัง Job จะรอตลอดไป
</details>

## อ่านต่อ

- [Argo CD: Sync Phases and Waves](https://argo-cd.readthedocs.io/en/stable/user-guide/sync-waves/)
- [Martin Fowler: Parallel Change](https://martinfowler.com/bliki/ParallelChange.html) ต้นเรื่องของ expand/contract
- [PostgreSQL: ALTER TABLE](https://www.postgresql.org/docs/18/sql-altertable.html) ดูหัวข้อ Notes เรื่องล็อก

[← 9.4](4-rollback.md) · [↑ บทที่ 9](../09-gitops.md) · [ถัดไป: 9.6 หลายแอป หลายทีม →](6-platform.md)
