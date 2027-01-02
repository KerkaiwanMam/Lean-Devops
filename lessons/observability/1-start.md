# 10.1 เห็นระบบครั้งแรก

**จบตอนนี้ทำได้:** เปิดระบบเฝ้าครบชุดในเครื่อง ส่ง request หนึ่งครั้ง แล้วตามหามันจนเจอในทั้ง metric, log และ trace

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + แบบฝึก 30 นาที · **ต้องรู้ก่อน:** [4.5 Compose](../docker/5-compose.md)

บทก่อน ๆ ทำให้ระบบรันได้และแก้ตัวเองได้ แต่ถ้าผู้ใช้โทรมาว่า "เว็บช้า" ตอนนี้คุณจะเปิดอะไรดู `docker logs` ทีละตัวหรือ

## 1. Monitoring กับ observability

**Monitoring** คือเฝ้าสิ่งที่รู้อยู่แล้วว่าอาจพัง เช่น disk เต็ม ตอบได้ว่า "พังไหม"

**Observability** คือระบบส่งข้อมูลออกมามากพอจนตอบคำถามที่ไม่เคยนึกถึงมาก่อนได้ โดยไม่ต้องแก้โค้ดเพิ่ม เช่น "ทำไมช้าเฉพาะลูกค้ารายนี้ ตั้งแต่บ่ายสอง"

ทั้งสองใช้ข้อมูลชุดเดียวกัน เรียกว่า **สัญญาณ** (signals) มีสามแบบหลัก

| สัญญาณ | คืออะไร | ตอบคำถาม | ราคา |
|---|---|---|---|
| **Metric** | ตัวเลขที่นับไว้แล้ว เก็บทุกไม่กี่วินาที | เกิดอะไร มากแค่ไหน ตั้งแต่เมื่อไร | ถูก ไม่ขึ้นกับจำนวนผู้ใช้ |
| **Trace** | เส้นทางของ request หนึ่งครั้งผ่านทุก service | เวลาหายไปตรงไหน | ปานกลาง มักเก็บแค่บางส่วน |
| **Log** | ข้อความหนึ่งบรรทัดต่อหนึ่งเหตุการณ์ | รายละเอียดว่าเกิดอะไร | แพงที่สุดต่อข้อมูลหนึ่งชิ้น |

ลำดับที่ใช้ตอนมีเรื่อง: **metric บอกว่ามีปัญหา → trace บอกว่าที่ไหน → log บอกว่าเพราะอะไร**

## 2. เปิด lab

```bash
cd labs/observability
./up.sh
```

```console
✓ แอปตอบ (1 วินาที)
✓ metric (11 วินาที)
✓ log (0 วินาที)
✓ trace (20 วินาที)
✓ Grafana (0 วินาที)
```

ครั้งแรกดาวน์โหลด image หลายตัว จากนั้นทั้งชุด 12 container ใช้ memory ราว 1 GB

```mermaid
flowchart LR
  U["users<br/>ผู้ใช้จำลอง 20 ครั้ง/วินาที"] --> L[links]
  L --> C[checker]
  L --> R[(redis)]
  P[Prometheus] -.->|ดึง metric ทุก 5 วินาที| L
  P -.-> C
  L -->|trace| O[Collector]
  C -->|trace| O
  L -->|log| O
  C -->|log| O
  O --> T[(Tempo)]
  O --> K[(Loki)]
  P --> G[Grafana]
  T --> G
  K --> G
  P --> A[Alertmanager] --> W[pager]
```

ฝั่งซ้ายบนคือระบบที่เราเฝ้า ที่เหลือคือระบบเฝ้า

| ตัว | หน้าที่ |
|---|---|
| `links` | แอปย่อลิงก์ตัวเดิม แต่ก่อนรับลิงก์ต้องถาม `checker` |
| `checker` | ตรวจว่าลิงก์ปลอดภัยไหม ใช้เวลา 5–20 ms |
| `users` | ส่ง request ตลอดเวลา และ**นับผลจากฝั่งผู้ใช้เอง** |
| Prometheus | เก็บ metric และคำนวณ alert |
| Collector | รับ trace กับ log แล้วส่งต่อ |
| Loki, Tempo | เก็บ log, เก็บ trace |
| Grafana | หน้าจอเดียวที่ดูได้ทุกอย่าง |
| Alertmanager, pager | ส่งข้อความ, มือถือจำลองของเวร |

## 3. ดูด้วยตา

เปิด <http://localhost:3000/d/links> จะเห็น dashboard ที่ตอน 10.4 จะอธิบายทีละช่อง ตอนนี้ดูแค่สามเรื่อง

- แถวบนสุดเป็นสีเขียว แปลว่าผู้ใช้ปกติดี
- ช่อง Traffic มีเส้นราว 20 request/วินาทีรวมกัน
- ช่อง Latency เส้น p95 อยู่ราว 20–25 ms

## 4. ตาม request หนึ่งครั้ง

ส่งเอง หนึ่งครั้ง ใส่ชื่อไว้ให้หาเจอ

```bash
curl -X POST localhost:8080/links -A "me" \
  -H 'Content-Type: application/json' -d '{"url":"https://shop.example/a"}'
```

lab มีคำสั่งสั้นสำหรับถามข้อมูลจาก terminal โหลดก่อนหนึ่งครั้งต่อหนึ่ง terminal

```bash
. ./lib.sh
```

**Log** หาจากชื่อที่ใส่ไว้

```bash
logs '{service_name="links"} |= "\"me\""' 1
```

ได้หนึ่งบรรทัด (จัดย่อหน้าให้อ่านง่าย)

```json
{
  "time": "2027-01-02T06:59:37+0000", "level": "info", "msg": "request",
  "method": "POST", "path": "/links", "code": 201, "ms": 19.8, "client": "me",
  "trace_id": "ad75415a073470315d1e09d358000c01"
}
```

**Trace** เอา `trace_id` จาก log ไปเปิด

```bash
trace ad75415a073470315d1e09d358000c01
```

```console
POST /links                    links       20.6ms |██████████████████████████████|
  GET                          links       17.9ms | ██████████████████████████   |
    GET /check                 checker     15.6ms |   ██████████████████████     |
      lookup blocklist         checker     14.3ms |    ████████████████████      |
  SET                          links        0.5ms |                           █  |
  LPUSH                        links        0.2ms |                            █ |
  LTRIM                        links        0.1ms |                            █ |
```

อ่านได้ทันทีโดยไม่ต้องรู้โค้ด: 20.6 ms หมดไปกับ `checker` 15.6 ms ส่วน Redis สามคำสั่งรวมกันไม่ถึง 1 ms ถ้าจะทำให้เร็วขึ้น ต้องไปที่ `lookup blocklist` ปรับ Redis ไปก็ไม่มีผล

**Metric** หา request นี้ไม่เจอ และนั่นคือสิ่งที่ถูกต้อง

```bash
q 'sum by (code)(rate(http_requests_total{service="links",path="/links"}[1m]))'
```

```console
code=201 service=links	3.58
```

มันถูกนับรวมไปแล้ว metric จำไม่ได้ว่าใครเป็นใคร แลกกับขนาดที่เท่าเดิมไม่ว่าจะมีผู้ใช้สิบคนหรือสิบล้านคน

## 5. OpenTelemetry อยู่ตรงไหน

[OpenTelemetry](https://opentelemetry.io/docs/what-is-opentelemetry/) (OTel) คือมาตรฐานกลางของการสร้างและส่งสัญญาณ มีไลบรารีสำหรับแอป และ **Collector** สำหรับรับส่ง **มันไม่ใช่ที่เก็บ และไม่มีหน้าจอ**

ประโยชน์คือแอปผูกกับมาตรฐาน ไม่ผูกกับยี่ห้อ บริษัทที่ใช้ Datadog, Grafana Cloud หรือ CloudWatch รับข้อมูลรูปแบบนี้ได้ ย้ายยี่ห้อแล้วแก้ที่ Collector ไม่ต้องแก้แอป

ใน lab ใช้ OTel กับ trace ส่วน metric ใช้ไลบรารีของ Prometheus ซึ่งเป็นแบบที่เจอในงานบ่อย หลักการเดียวกัน

## ใช้อะไรในที่ทำงาน

| แบบ | ตัวอย่าง | เหมาะกับ |
|---|---|---|
| ดูแลเอง | ชุดเดียวกับ lab, VictoriaMetrics, Elasticsearch | มีคนดูแล อยากคุมค่าใช้จ่าย |
| บริการสำเร็จ | Datadog, New Relic, Grafana Cloud | ทีมเล็ก จ่ายเงินแทนเวลา |
| ของ cloud | CloudWatch, Azure Monitor | เริ่มง่ายเพราะมีอยู่แล้ว |

ชื่อปุ่มต่างกัน แต่ความคิดในบทนี้ใช้ได้กับทุกตัว: วัดจากผู้ใช้, percentile, label, SLO, alert ที่อาการ

## แบบฝึก

1. หา trace ของ `GET /links/<link_id>` หนึ่งอันด้วย `traces '{name="GET /links/<link_id>"}' 1` แล้ว `trace` ดู ใช้กี่ span ผ่านกี่ service
2. ส่งลิงก์ `https://evil.bad.example/` ได้รหัสอะไร ตามหาใน log กับ trace
3. ปิด `checker` ด้วย `docker compose stop checker` รอ 30 วินาที จดว่าเห็นความเปลี่ยนแปลงที่ช่องไหนของ dashboard ก่อน แล้วเปิดกลับ

<details><summary>แนวตอบ</summary>

1. สอง span คือตัว request กับ `GET` ไป Redis อยู่ใน service เดียว เพราะการเปิดลิงก์ไม่ต้องถาม `checker`
2. 422 มีทั้งใน log และ trace ระดับ `info` เพราะระบบทำงานถูกแล้ว คนส่งต่างหากที่ส่งลิงก์ไม่ดี
3. Errors ขึ้นทั้งสองเส้น, กราฟของ `checker` ขาดหาย และช่อง log ด้านล่างมี `"reason": "ConnectionError"`
</details>

## เช็กความเข้าใจ

1. ลูกค้าแจ้งว่าช้าเฉพาะบางครั้ง เปิดสัญญาณไหนก่อน เพราะอะไร
2. ทำไมหา request ของลูกค้าคนหนึ่งใน metric ไม่เจอ
3. หัวหน้าบอกว่า "เราใช้ OpenTelemetry อยู่แล้ว ไม่ต้องมี Grafana" ตอบอย่างไร

<details><summary>เฉลย</summary>

1. metric ดูว่ามากแค่ไหนและเริ่มเมื่อไร แล้วเปิด trace ของครั้งที่ช้า
2. metric เก็บแค่ยอดรวมต่อกลุ่ม ต้องใช้ log หรือ trace
3. OpenTelemetry สร้างและส่งข้อมูล แต่ไม่เก็บและไม่แสดงผล ต้องมีที่เก็บกับหน้าจออยู่ดี
</details>

## อ่านต่อ

- [OpenTelemetry: Signals](https://opentelemetry.io/docs/concepts/signals/) · [Observability primer](https://opentelemetry.io/docs/concepts/observability-primer/)

[↑ บทที่ 10](../10-observability-sre.md) · [ถัดไป: 10.2 Metric →](2-metrics.md)
