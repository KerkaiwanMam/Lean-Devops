# 10.4 Dashboard ที่ใช้ตอนไฟไหม้

**จบตอนนี้ทำได้:** ออกแบบ dashboard หน้าเดียวที่ตอบได้ใน 30 วินาทีว่าผู้ใช้เดือดร้อนไหม และเก็บเป็นไฟล์ใน Git

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [10.3](3-promql.md)

dashboard ส่วนใหญ่มี 40 ช่องและไม่มีใครเปิด เพราะใส่ทุกอย่างที่วัดได้ แทนที่จะใส่สิ่งที่ต้องตอบ

## 1. วัดอะไร: Four Golden Signals

[Google SRE](https://sre.google/sre-book/monitoring-distributed-systems/) บอกว่าถ้าวัดระบบที่มีผู้ใช้ได้แค่สี่อย่าง ให้วัดสี่นี้

| สัญญาณ | คำถาม | ใน lab |
|---|---|---|
| **Latency** | ผู้ใช้รอนานไหม | p50, p95, p99 ของ `links` |
| **Traffic** | มีคนใช้เท่าไร | request/วินาที แยกตามหน้า |
| **Errors** | ล้มเหลวกี่เปอร์เซ็นต์ | 5xx จากแอป เทียบกับที่ผู้ใช้เจอ |
| **Saturation** | ใกล้เต็มแค่ไหน | request ที่กำลังทำ เทียบกับจำนวน thread |

ชื่ออื่นที่จะเจอ: **RED** (Rate, Errors, Duration) คือสามตัวแรก ใช้กับ service ส่วน [**USE**](https://www.brendangregg.com/usemethod.html) (Utilization, Saturation, Errors) ใช้กับทรัพยากร เช่น CPU และ disk

**Latency ต้องแยก error ออก** request ที่พังมักตอบเร็ว ถ้ารวมกัน ยิ่งพังมากกราฟยิ่งดูเร็ว

## 2. อ่าน dashboard ของ lab

<http://localhost:3000/d/links> เรียงจากบนลงล่างตามลำดับคำถาม

| แถว | ตอบคำถาม |
|---|---|
| 1. ตัวเลขใหญ่ | ผู้ใช้เดือดร้อนไหม (เทียบกับเป้า มีสี) |
| 2. Traffic, Errors | เริ่มเมื่อไร มากแค่ไหน |
| 3. Latency, Saturation | ช้าไหม เต็มไหม |
| 4. checker, memory, CPU | น่าจะมาจากไหน |
| 5. log ระดับ error | ข้อความว่าอะไร |

รายละเอียดที่ช่วยตอนรีบ

- **เส้นเป้า** ช่อง Latency มีเส้นประที่ 0.3 วินาที ไม่ต้องจำว่าเท่าไรถือว่าช้า
- **เส้นตั้ง "เปลี่ยนเวอร์ชัน"** ขึ้นทุกครั้งที่มีเวอร์ชันใหม่ คำถามแรกของทุกเหตุการณ์คือ "เพิ่งเปลี่ยนอะไร"
- **แกนเริ่มที่ 0** ไม่อย่างนั้นการขยับเล็กน้อยดูเหมือนภูเขา
- **ชื่อช่องเป็นคำถามหรือบอกเพดาน** เช่น "Memory ของแอป (เต็มที่ 256 MiB)"
- **จุดบนกราฟ Latency** คือ **exemplar** ตัวอย่าง request จริง กดแล้วไป trace ได้ (ตอน 10.6)

## 3. นับสองฝั่ง

ช่อง Errors มีสองเส้น คือที่แอปนับเอง กับที่ผู้ใช้เจอ ปกติทับกัน สั่งให้ Compose สร้าง `links` ใหม่ แล้วดู

```bash
docker compose up -d --force-recreate links
```

ตอนเราทำ ผู้ใช้เจอ error พุ่งถึง **30%** ราว 10 วินาที ส่วนแอปนับได้ **0** ไม่ใช่เพราะ metric เสีย แต่ตอนนั้นไม่มีแอปให้นับ request ที่ไปไม่ถึงไม่มีทางถูกนับโดยตัวมันเอง

เอกสารของ Prometheus จึงแนะนำให้[วัดทั้งสองฝั่ง](https://prometheus.io/docs/practices/instrumentation/#online-serving-systems) ในงานจริงฝั่งผู้ใช้คือ

| วิธี | เห็นอะไร |
|---|---|
| metric ของ load balancer | ทุก request ที่มาถึงหน้าบ้าน แม้แอปล่ม |
| **Synthetic / blackbox** | โปรแกรมที่เรียกเว็บจากข้างนอกทุกนาที |
| RUM (real user monitoring) | เวลาจริงในเบราว์เซอร์ของผู้ใช้ |

ใน lab `users` ทำหน้าที่นี้

## 4. Saturation ดูยากที่สุด

CPU 20% แปลว่ายังว่างหรือ ไม่เสมอไป `links` มี 8 thread ทำพร้อมกันได้ 8 request ถ้าทุกตัวรอ database อยู่ CPU ว่างแต่ request ที่เก้าต้องรอ

จึงวัดสิ่งที่จะหมดก่อน: `http_requests_in_progress` เส้นประอยู่ที่ **7** ไม่ใช่ 8 ตอนแรกเราวาดไว้ที่ 8 แล้วพบว่ากราฟไม่เคยถึงแม้ระบบเต็มสนิท เพราะ thread ที่แปดกำลังตอบ `/metrics` ให้ Prometheus อยู่

| ระบบ | สิ่งที่มักหมดก่อน |
|---|---|
| เว็บแบบ thread | thread, connection ไป database |
| Database | connection, disk I/O |
| คิว | อายุของงานที่เก่าที่สุด |
| Node.js | event loop |

## 5. Dashboard เป็นไฟล์

ใน lab ไม่มีใครกดสร้าง dashboard Grafana อ่านจาก [`grafana/`](../../labs/observability/grafana) ตอนเปิด เรียก **provisioning**

```yaml
# provisioning/dashboards/all.yaml
providers:
  - { name: lab, type: file, allowUiUpdates: true, options: { path: /var/lib/grafana/dashboards } }
```

วิธีแก้ที่ใช้ได้จริง

1. แก้บนหน้าจอจนพอใจ
2. Export เป็น JSON แล้วบันทึกทับ `dashboards/links.json`
3. commit

ถ้าแก้แต่บนหน้าจอ วันที่ Grafana หายก็หายหมด และไม่มีใครรู้ว่าใครเปลี่ยนเส้นเป้า

## 6. กฎที่ทำให้คนเปิดจริง

- **หนึ่งหน้าต่อหนึ่ง service** เนื้อหาสำคัญจบในจอเดียวไม่ต้องเลื่อน
- **ไม่ใส่สองแกนในกราฟเดียว** ตาจะจับคู่เส้นกับแกนผิด แยกเป็นสองช่อง
- **สีแดงใช้กับเรื่องแย่เท่านั้น** ถ้าเส้นปกติเป็นสีแดง วันที่แดงจริงจะไม่มีใครสะดุ้ง
- **ลบช่องที่ไม่มีใครใช้** หลังเหตุการณ์ทุกครั้ง ถามว่าช่องไหนช่วย ช่องไหนหายไป
- **ไม่มีใครต้องนั่งเฝ้า** ถ้าต้องเฝ้าจอ แปลว่าขาด alert (ตอน 10.8)

## แบบฝึก

1. สร้างช่องใหม่ "Redis: memory ที่ใช้" จาก `redis_memory_used_bytes` ตั้งหน่วยให้ถูก แล้วบันทึกลงไฟล์ JSON ปิดเปิด Grafana ให้เห็นว่ายังอยู่
2. เปิด `./fault.sh 4` ดู dashboard 1 นาที เขียนว่าช่องไหนขยับก่อน แล้ว `reset`
3. ให้คนที่ไม่เคยเห็นเปิดดู 30 วินาที แล้วถามว่า "ผู้ใช้เดือดร้อนไหม" ถ้าตอบไม่ได้ แก้อะไร
4. ร่าง dashboard บนกระดาษสำหรับ database ในที่ทำงานหรือในบท 6 ไม่เกิน 8 ช่อง

<details><summary>แนวตอบ</summary>

1. หน่วย `bytes(IEC)` เพิ่มเพดานเป็นเส้นประด้วยถ้าตั้ง `maxmemory`
2. Traffic พุ่งก่อน ตามด้วย CPU ส่วน Latency แทบไม่ขยับ ทั้งที่ผู้ใช้รอนานขึ้นมาก เหตุผลอยู่ในตอน 10.11 ข้อ 4
3. มักเป็นเพราะไม่มีเป้าให้เทียบ หรือช่องสำคัญอยู่ล่างเกินไป
4. เช่น query/วินาที, error, latency p95, connection ที่ใช้เทียบเพดาน, replication lag, disk ที่เหลือ, cache hit, query ที่นานที่สุด
</details>

## เช็กความเข้าใจ

1. Four golden signals มีอะไรบ้าง ตัวไหนบอกล่วงหน้าได้
2. ผู้ใช้โทรมาว่าเข้าไม่ได้ แต่กราฟ error เป็น 0% ตลอด เป็นไปได้อย่างไร
3. ทำไมต้องมีเส้นบอกการ deploy บนกราฟ

<details><summary>เฉลย</summary>

1. Latency, Traffic, Errors, Saturation ตัวสุดท้ายบอกได้ก่อนผู้ใช้รู้สึก
2. request ไปไม่ถึงแอป (ล่ม, DNS, load balancer) หรือแอปตอบ error ด้วยรหัส 200
3. การเปลี่ยนแปลงเป็นผู้ต้องสงสัยแรกเสมอ เห็นเวลาตรงกันก็ตัดสินใจย้อนได้เลย
</details>

## อ่านต่อ

- [Monitoring Distributed Systems](https://sre.google/sre-book/monitoring-distributed-systems/) · [Grafana dashboard best practices](https://grafana.com/docs/grafana/latest/dashboards/build-dashboards/best-practices/)

[← 10.3](3-promql.md) · [↑ บทที่ 10](../10-observability-sre.md) · [ถัดไป: 10.5 Log →](5-logs.md)
