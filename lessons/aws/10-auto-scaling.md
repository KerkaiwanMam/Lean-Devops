# 6.10 Auto Scaling: เครื่องหายแล้วมาใหม่เอง

**จบตอนนี้ทำได้:** สร้างกลุ่มเครื่องที่ซ่อมตัวเองและเพิ่มลดตามโหลด และเปลี่ยนเวอร์ชันทั้งกลุ่มโดยไม่มี request เสีย

## สามชิ้น

| ชิ้น | ตอบว่า | เหมือนกับ |
|---|---|---|
| **Launch template** | เครื่องใหม่หน้าตาอย่างไร | ใบสเปกพนักงาน |
| **Auto Scaling group (ASG)** | ต้องมีกี่เครื่อง อยู่ AZ ไหน | ฝ่ายบุคคลที่รักษาจำนวนคน |
| **Scaling policy** | เมื่อไรควรเพิ่มหรือลด | กฎเรียกคนเพิ่มตอนร้านแน่น |

บทความเก่าใช้ *launch configuration* บัญชีที่เปิดตั้งแต่ 1 ตุลาคม 2024 สร้างแบบนั้นไม่ได้แล้ว ใช้ launch template ([AWS](https://docs.aws.amazon.com/autoscaling/ec2/userguide/migrate-to-launch-templates.html))

**min / desired / max:** `min` ห้ามต่ำกว่า, `desired` ที่ต้องการตอนนี้, `max` เพดานซึ่ง **กันบิลบาน** ด้วย

ASG มีประโยชน์แม้ไม่ต้องขยาย แค่ `min=1 max=1` ก็ได้เครื่องที่เสียแล้วสร้างใหม่เอง

## ซ่อมตัวเอง

ค่าเริ่มต้น ASG ดูแค่ว่า **เครื่อง** ยังอยู่ไหม แอปค้างแต่เครื่องเปิดอยู่ก็ถือว่าปกติ ต้องตั้ง health check type เป็น **`ELB`** จึงจะใช้ผลของ load balancer ด้วย ([ELB health checks](https://docs.aws.amazon.com/autoscaling/ec2/userguide/as-add-elb-healthcheck.html))

**Grace period** คือเวลาที่ให้เครื่องใหม่ตั้งตัวก่อนเริ่มตัดสิน

> **กับดักวนตาย:** grace period สั้นกว่าเวลาที่แอปเปิด → ถูกตัดสินว่าป่วย → ถูกลบ → สร้างใหม่ → วนไม่จบ อาการคือมีเครื่องเกิดและตายทุกไม่กี่นาที

## เพิ่มลดตามโหลด

**Target tracking** เหมือนเครื่องปรับอากาศ ตั้งเป้าไว้แล้วมันปรับเอง เช่น CPU เฉลี่ย 50%

| ตัวชี้วัด | เหมาะกับ |
|---|---|
| CPU เฉลี่ย | งานที่ใช้ CPU |
| Request ต่อเครื่อง (`ALBRequestCountPerTarget`) | เว็บที่รอ database หรือ API อื่น ซึ่ง CPU ไม่ขึ้นแม้จะแน่น |
| ความยาว queue ต่อเครื่อง | worker |

- **Instance warmup** บอกว่าเครื่องใหม่ใช้เวลานานแค่ไหนจึงนับรวม ตั้งสั้นไปจะเพิ่มเครื่องเกิน
- ขยายไม่ทันโหลดที่พุ่งในไม่กี่วินาที ให้ตั้งเป้าต่ำลง, เพิ่มล่วงหน้าตามเวลา หรือทำให้เครื่องเปิดเร็วขึ้น
- **เครื่องเปิดเร็วขึ้น** ด้วย AMI ที่ลงทุกอย่างไว้แล้ว lab นี้ติดตั้ง Docker และ build ใหม่ทุกครั้งจึงใช้หลายนาที ตั้งใจให้เห็นปัญหานี้
- ขยายแอปแล้ว **คอขวดย้ายไป database** ดูจำนวน connection ด้วย

## เปลี่ยนเวอร์ชัน: instance refresh

แก้ launch template แล้วเครื่องเดิม **ไม่เปลี่ยน** ต้องสั่ง **instance refresh** ให้ทยอยแทน

| ค่า | ความหมาย |
|---|---|
| `MinHealthyPercentage` | ระหว่างเปลี่ยน ต้องเหลือเครื่องพร้อมกี่ % |
| `MaxHealthyPercentage` | ยอมให้เกินได้ถึงกี่ % |

- 100 / 200: สร้างชุดใหม่ก่อน แล้วค่อยปิดชุดเก่า ปลอดภัยสุด จ่ายเพิ่มชั่วคราว lab ใช้แบบนี้
- ถ้าไม่ระบุ ค่าเริ่มต้นของ API คือ 90 / 100 ([RefreshPreferences](https://docs.aws.amazon.com/autoscaling/ec2/APIReference/API_RefreshPreferences.html)) กลุ่มเล็กจึงควรตั้งเองเสมอ

`InstanceWarmup` ต้องนานกว่าเวลาที่แอปเปิดจริง ไม่เช่นนั้นเครื่องเก่าอาจถูกปิดก่อนเครื่องใหม่พร้อม

## Lab บน AWS

**ค่าใช้จ่าย:** ผมประเมินราว $0.07–0.10 ต่อชั่วโมง สำหรับ ALB หนึ่งตัว, EC2 สองเครื่อง และ public IPv4 ของทั้งคู่ ตัวอย่างค่า ALB จาก AWS คือ $0.0225 ต่อชั่วโมงบวกตามการใช้ ([ELB pricing](https://aws.amazon.com/elasticloadbalancing/pricing/)) ระหว่างขยายหรือเปลี่ยนเวอร์ชันจะสูงกว่านี้ **ลืมไว้หนึ่งเดือนคือหลายสิบดอลลาร์** ทำให้จบในรอบเดียวแล้วลบ

```text
เรา ──80──▶ [sg-lb] ALB ──80──▶ [sg-app] EC2 (AZ a), EC2 (AZ b)
```

lab วาง EC2 ใน public subnet เพื่อเลี่ยงค่า NAT Gateway แต่ security group รับเฉพาะจาก ALB ใน production ให้วางใน private subnet

```bash
cd labs/aws/ha
./up.sh
./status.sh       # รอจน healthy ทั้งสองเครื่อง ราว 5 นาที
```

ตั้งตัวแปร `URL` เป็นที่อยู่จาก `status.sh` แล้วเปิดอีก terminal ไว้ยิง

```bash
../../ha/probe.py "$URL" --seconds 600 --rate 5
```

### 1. ฆ่าหนึ่งเครื่อง

```bash
aws ec2 terminate-instances --instance-ids <เครื่องหนึ่งจาก status.sh>
```

จดสามตัวเลข: เสียกี่ request, กี่วินาทีจึงหยุดเสีย, กี่นาทีจึงมีเครื่องใหม่ที่ healthy เทียบกับ lab ในเครื่องตอน 6.9

### 2. ดึงออกอย่างสุภาพ

```bash
aws autoscaling terminate-instance-in-auto-scaling-group \
  --instance-id <อีกเครื่อง> --no-should-decrement-desired-capacity
```

คำสั่งนี้ให้ ASG จัดการ จึงถอดออกจาก target group ตามลำดับก่อนปิด คาดว่าเสียน้อยกว่าข้อ 1 วัดแล้วบันทึกว่าจริงไหม

### 3. ปล่อยเวอร์ชันใหม่

```bash
./release.sh v2
```

ดูใน `probe.py` ว่าคำตอบเปลี่ยนจาก `v1-…` เป็น `v2-…` โดยไม่มี `x`

### 4. ขยายด้วยโหลด

เข้าเครื่อง **ทุกเครื่อง** ผ่าน Session Manager แล้วทำให้ CPU ทำงาน

```bash
timeout 600 sh -c 'yes > /dev/null & yes > /dev/null & wait'
```

ดู `./status.sh` ว่าเพิ่มเครื่องเมื่อไร และลดกลับเมื่อไร ขาลดช้ากว่าขาเพิ่มโดยตั้งใจ คำสั่งหยุดเองใน 10 นาที เพื่อไม่ให้มีค่า CPU ส่วนเกินค้าง

### 5. ทำให้พัง

- ตั้ง grace period เป็น 30 วินาทีแล้วฆ่าหนึ่งเครื่อง ดูวงจรวนตายใน `status.sh` แล้วแก้กลับเป็น 420

  ```bash
  aws autoscaling update-auto-scaling-group --auto-scaling-group-name lean-devops-ha --health-check-grace-period 30
  ```

- รัน `labs/demo/smoke-test.sh` กับที่อยู่ของ ALB หลายครั้ง ทำไมผ่านบ้างไม่ผ่านบ้าง

  <details><summary>เฉลย</summary>

  ลิงก์เก็บใน memory ของเครื่องที่สร้าง ถ้าคำขอถัดไปไปอีกเครื่องจะได้ 404 ต้องเก็บใน Redis หรือ database กลาง
  </details>

### 6. ลบ

```bash
./down.sh
```

**ห้ามลบแค่ EC2 ด้วยมือ** เพราะ ASG จะสร้างใหม่มาแทน ต้องลบกลุ่มก่อน

## เช็กความเข้าใจ

1. ลบ EC2 แล้วมันกลับมาเรื่อย ๆ เพราะอะไร
2. แก้ launch template แล้วเว็บยังเป็นเวอร์ชันเก่า
3. CPU 20% แต่เว็บช้าและ ASG ไม่เพิ่มเครื่อง ทำอย่างไร

<details><summary>เฉลย</summary>

1. อยู่ใน ASG ซึ่งรักษาจำนวนไว้ ให้ลดหรือลบที่กลุ่ม
2. เครื่องเดิมไม่เปลี่ยนเอง ต้องทำ instance refresh
3. หาว่ารออะไร เช่น database ถ้าเครื่องเป็นคอขวดจริงให้วัดจาก request ต่อเครื่องแทน CPU ถ้า database เป็นคอขวด เพิ่มเครื่องยิ่งแย่ลง
</details>

[← 6.9](9-load-balancing.md) · [ถัดไป: 6.11 DNS และ CDN →](11-dns-cdn.md)
