# 10.5 Log: ค้นได้ ไม่ใช่แค่มี

**จบตอนนี้ทำได้:** เขียน log แบบมีโครงสร้าง ค้นข้ามทุก service ด้วย LogQL และรู้ว่าอะไรห้ามอยู่ใน log

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [10.3](3-promql.md), [4.10 log ของ container](../docker/10-production.md)

`docker logs` ใช้ได้เมื่อมีเครื่องเดียว พอมี 20 Pod ที่เกิดและตายตลอดวัน Pod ที่พังก็หายไปพร้อม log ของมัน จึงต้องส่งออกไปเก็บที่เดียว

## 1. หนึ่งบรรทัด หนึ่งเหตุการณ์ มีชื่อช่อง

แบบที่คนอ่านง่าย แต่เครื่องค้นยาก

```text
ERROR: could not check link for shop.example after 2 tries (user 1842)
```

แบบมีโครงสร้าง (structured)

```json
{"time": "2027-01-02T06:48:46+0000", "level": "error", "msg": "ถาม checker ไม่สำเร็จ",
 "host": "shop.example", "reason": "HTTPError", "trace_id": "7186696e6495cc6ee04579f588391720"}
```

คำถาม "host ไหนพังมากที่สุด" ตอบได้ทันทีโดยไม่ต้องเขียน regex และเปลี่ยนคำในข้อความแล้วการค้นไม่พัง

สามข้อที่ทำให้ใช้ได้จริง

- **ข้อความคงที่ ค่าที่เปลี่ยนอยู่ในช่อง** `"msg": "ถาม checker ไม่สำเร็จ", "host": ...` ไม่ใช่ `"msg": "ถาม checker สำหรับ shop.example ไม่สำเร็จ"`
- **มี `trace_id` ทุกบรรทัด** ดึงจาก span ปัจจุบัน แอปไม่ต้องส่งต่อเอง
- **ชื่อช่องเหมือนกันทุก service** ถ้าที่หนึ่งใช้ `status` อีกที่ใช้ `code` จะค้นข้ามกันไม่ได้

**ระดับ** ใช้ให้มีความหมาย

| ระดับ | ใช้เมื่อ |
|---|---|
| `error` | งานนั้นล้มเหลว และควรมีคนดูภายหลัง |
| `warning` | ผิดปกติแต่ระบบจัดการเองได้ เช่น ลองใหม่แล้วผ่าน |
| `info` | เหตุการณ์ปกติที่อยากย้อนดู |
| `debug` | ปิดใน production |

ผู้ใช้กรอกข้อมูลผิดไม่ใช่ `error` ถ้าใช่ คนจะชินกับหน้าจอแดง

## 2. เส้นทางของ log

แอปแค่พิมพ์ออก stdout ไม่ต้องรู้ว่าไปเก็บที่ไหน ([Twelve-Factor: Logs](https://12factor.net/logs))

```mermaid
flowchart LR
  A["แอป<br/>stdout"] --> D["Docker<br/>พักไว้ถ้าปลายทางล่ม"] --> C["Collector<br/>เติม service.name"] --> L[(Loki)] --> G[Grafana]
```

```yaml
logging:
  driver: fluentd
  options:
    fluentd-async: "true" # collector ล่ม แอปต้องไม่ล่มตาม
```

**บรรทัด `fluentd-async` สำคัญกว่าที่เห็น** เราปิด Collector 25 วินาทีระหว่างมีผู้ใช้ 20 ครั้ง/วินาที

| วัด | ผล |
|---|---|
| request ที่ผู้ใช้เจอว่าพัง | 0 |
| log ที่หาย | ไม่พบ ทุกช่วง 10 วินาทีมีราว 190–210 บรรทัดเท่าเดิม |

Docker พักไว้ใน memory แล้วส่งตามเมื่อ Collector กลับมา ถ้าไม่ใส่ตัวเลือกนี้ [เอกสารระบุว่า](https://docs.docker.com/engine/logging/drivers/fluentd/) container จะหยุดทันทีเมื่อต่อปลายทางไม่ได้ **ระบบเฝ้าต้องไม่ทำให้ของที่เฝ้าล้ม**

## 3. LogQL

[Loki](https://grafana.com/docs/loki/latest/) ทำ index เฉพาะ **label** ไม่ทำ index เนื้อความ จึงถูก แต่ต้องเลือก label ก่อนเสมอ

```logql
{service_name="links"} |= "POST" | json | code >= 500 | line_format "{{.path}} {{.ms}}"
```

อ่านจากซ้ายไปขวาเหมือน pipe ใน shell

| ส่วน | ทำอะไร |
|---|---|
| `{service_name="links"}` | เลือกกอง log บังคับต้องมี |
| `\|= "POST"` | มีคำนี้ (`!=` ไม่มี, `\|~` regex) เร็ว ใส่ก่อน `json` |
| `\| json` | แยกเป็นช่อง |
| `\| code >= 500` | กรองด้วยช่อง |
| `\| line_format` | จัดหน้าตาใหม่ |

ลองใน Grafana เมนู **Explore** เลือก Loki หรือใน terminal

```bash
logs '{service_name="links"} | json | level="error" | msg!="request"' 3
```

**Log กลายเป็นตัวเลขได้** เป็นทางตอบคำถามที่ metric ไม่มี label ให้

```bash
logq 'topk(3, sum by (client)(count_over_time({service_name="links"} | json | msg="request" [1m])))'
```

```console
client=web/1.0	977
```

```bash
logq 'sum by (host)(count_over_time({service_name="links"} | json | reason="HTTPError" [5m]))'
```

คำสั่งหลังคือกุญแจของโจทย์ข้อ 2 metric เห็นแค่ว่า error 5% ส่วน log บอกว่า 5% นั้นเป็นลูกค้ารายเดียวทั้งหมด

ใช้แบบนี้ตอนสืบ อย่าใช้กับ alert หรือ dashboard ที่เปิดตลอด เพราะต้องอ่านเนื้อ log ใหม่ทุกครั้ง อยากดูประจำให้ทำเป็น metric

## 4. Label ของ Loki ก็มี cardinality

กฎเดียวกับ Prometheus: [label น้อยและมีค่าจำกัด](https://grafana.com/docs/loki/latest/get-started/labels/bp-labels/) lab ใช้แค่ `service_name`

แล้ว `trace_id` ที่ต้องค้นบ่อยล่ะ เก็บเป็น **structured metadata** คือแนบไปกับบรรทัดโดยไม่อยู่ใน index

```bash
logs '{service_name=~"links|checker"} | trace_id="ad75415a073470315d1e09d358000c01"'
```

ได้ log ของทุก service ที่ request นั้นผ่าน ในคำสั่งเดียว นี่คือเหตุผลที่ต้องมี `trace_id`

## 5. ราคา

Log โตตาม traffic ส่วน metric ไม่โต ใน lab ที่ 20 request/วินาที

| | ต่อวินาที | ต่อวัน (คำนวณ) |
|---|---|---|
| จำนวน log ของสอง service | ราว 20 บรรทัด | 1.7 ล้านบรรทัด |
| ขนาดก่อนบีบอัด | ราว 4.2 kB | ราว 360 MB |

ที่ 2,000 request/วินาที จะเป็นราว 36 GB ต่อวัน ผู้ให้บริการหลายเจ้าคิดเงินตาม GB ที่รับเข้า ก่อนเปิดใช้ให้คูณดูก่อน

ลดโดยไม่เสียของสำคัญ

- ไม่ log ทุก request ที่สำเร็จ เก็บแค่บางส่วน แต่เก็บ error ทั้งหมด
- ปิด `debug`
- อายุต่างกันตามความสำคัญ lab ตั้ง `retention_period: 168h` (7 วัน)
- **log สำหรับตรวจสอบ (audit)** เช่น ใครลบข้อมูล เก็บแยก อายุยาว และคนทั่วไปแก้ไม่ได้

## 6. สิ่งที่ห้ามอยู่ใน log

รหัสผ่าน, token, cookie, header `Authorization`, เลขบัตร, เลขบัตรประชาชน, URL ที่มี key อยู่ใน query string

log ถูกส่งไปหลายที่ เก็บนาน และคนเข้าถึงได้มากกว่า database ใน lab เราจึง log แค่ `host` ของลิงก์ ไม่ log ทั้ง URL

กันสองชั้น: แอปไม่เขียนตั้งแต่แรก และ Collector ตัดช่องที่เสี่ยงทิ้ง **ถ้าหลุดไปแล้ว ถือว่ารั่ว** เปลี่ยน key นั้นก่อน แล้วค่อยลบ log

## แบบฝึก

1. นับ log แยกตาม `code` ใน 5 นาที
2. หา 3 request ที่ช้าที่สุดใน 5 นาทีจาก log (ใช้ `| json | ms > 30` แล้วปรับเลข)
3. เปิด `./fault.sh 2` แล้วตอบด้วย log อย่างเดียวว่าลูกค้ารายไหนกระทบและกระทบกี่เปอร์เซ็นต์ของเขา
4. เพิ่มขั้นใน `collector.yaml` ให้ลบช่อง `client` ออก ตรวจด้วย `./check.sh` แล้วพิสูจน์

<details><summary>แนวตอบ</summary>

1. `logq 'sum by (code)(count_over_time({service_name="links"} | json | msg="request" [5m]))'`
2. `logs '{service_name="links"} | json | ms > 30' 3`
3. `shop.example` นับที่สำเร็จไม่ได้จาก log ของ `links` เพราะไม่ได้ log host ตอนสำเร็จ ใช้ trace แทน `traces '{span.link.host="shop.example"}' 20` เห็นว่าพังทุกครั้ง บทเรียนคือช่องที่ใช้แยกกลุ่มต้องมีทั้งตอนสำเร็จและล้มเหลว
4. เนื้อ log เป็นข้อความ JSON ต้องแก้ที่ `body` เพิ่มบรรทัดนี้ใต้ `statements`

   ```yaml
   - 'replace_pattern(body, "\"client\": \"[^\"]*\", ", "")'
   ```

   ต้องมี single quote ครอบ เราลองแบบไม่ครอบแล้ว YAML อ่าน `: ` เป็น map และ Collector ไม่ยอมเปิด ซึ่ง `./check.sh` จับได้ก่อน
</details>

## เช็กความเข้าใจ

1. ทำไมไม่เขียน log ลงไฟล์ใน container
2. เพื่อนเสนอให้ `user_id` เป็น label ของ Loki จะได้ค้นเร็ว ตอบอย่างไร
3. ระบบเก็บ log ล่ม แอปควรเป็นอย่างไร

<details><summary>เฉลย</summary>

1. หายไปกับ container, ทำ disk เต็ม และต้องเข้าไปอ่านทีละตัว
2. ทำให้กอง log แตกเป็นล้านกอง ช้าและแพงกว่าเดิม ใช้ structured metadata หรือช่องใน JSON
3. ทำงานต่อ ยอมเสีย log ดีกว่าเสียผู้ใช้
</details>

## อ่านต่อ

- [Loki: Label best practices](https://grafana.com/docs/loki/latest/get-started/labels/bp-labels/) · [LogQL](https://grafana.com/docs/loki/latest/query/)
- [Twelve-Factor: Logs](https://12factor.net/logs)

[← 10.4](4-dashboard.md) · [↑ บทที่ 10](../10-observability-sre.md) · [ถัดไป: 10.6 Trace →](6-traces.md)
