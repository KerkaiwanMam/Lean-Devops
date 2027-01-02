# 10.6 Trace: เวลาหายไปไหน

**จบตอนนี้ทำได้:** ใส่ OpenTelemetry ในแอป อ่าน trace แล้วชี้ตัวการได้ และเก็บเฉพาะ trace ที่มีค่า

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [10.5](5-logs.md)

ระบบที่มีสอง service เดาได้ ระบบที่มียี่สิบ service เดาไม่ได้ trace ตอบตรง ๆ ว่า request นี้ผ่านใครบ้าง ใครใช้เวลาเท่าไร ใครพังก่อน

## 1. คำศัพท์

| คำ | ความหมาย |
|---|---|
| **Trace** | การเดินทางทั้งหมดของ request หนึ่งครั้ง มีเลขเดียวคือ `trace_id` |
| **Span** | งานหนึ่งชิ้นในนั้น มีเวลาเริ่ม เวลาจบ และรู้ว่าใครเป็นแม่ |
| **Attribute** | ข้อมูลแนบ span เช่น `link.host` ใส่ค่าที่หลากหลายได้ ไม่เหมือน label ของ metric |
| **Context propagation** | การส่งเลข trace ข้าม service |

ข้ามเครื่องได้เพราะ header หนึ่งตัวตามมาตรฐาน [W3C Trace Context](https://www.w3.org/TR/trace-context/)

```text
traceparent: 00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01      (ตัวอย่างจากมาตรฐาน)
             รุ่น  เลข trace                       span ของแม่       เก็บไหม
```

ถ้า trace ขาดครึ่ง สาเหตุแทบทุกครั้งคือมีใครสักคนไม่ส่ง header นี้ต่อ: proxy ที่ตัด header, คิว (ต้องใส่ในข้อความเอง), หรือไลบรารี HTTP ที่ไม่ได้ติดตั้งตัวช่วย

## 2. ใส่ในแอป

ส่วนใหญ่ไม่ต้องเขียน span เอง ไลบรารี **instrumentation** ทำให้

```python
provider = TracerProvider(resource=Resource.create({"service.name": "links", "service.version": "1"}))
provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter()))
trace.set_tracer_provider(provider)

FlaskInstrumentor().instrument_app(app, excluded_urls="healthz,metrics")  # request ที่เข้ามา
RequestsInstrumentor().instrument()                                       # request ที่ออกไป + header
RedisInstrumentor().instrument()                                          # คำสั่ง Redis
```

ที่อยู่ปลายทางมาจาก environment จึงไม่อยู่ในโค้ด

```yaml
OTEL_EXPORTER_OTLP_ENDPOINT: http://collector:4318
```

`BatchSpanProcessor` ส่งเป็นชุดจาก thread ข้างหลัง ผู้ใช้ไม่ต้องรอ

เขียนเองเฉพาะงานที่มีความหมายกับธุรกิจและไลบรารีมองไม่เห็น

```python
with tracer.start_as_current_span("lookup blocklist", attributes={"link.host": host}):
    ...
```

ไม่มีบรรทัดนี้ trace จะบอกแค่ว่า `GET /check` ช้า แต่ไม่รู้ว่าช้าตรงไหนข้างใน

ภาษาอื่นและแอปที่แก้โค้ดไม่ได้ มี [zero-code instrumentation](https://opentelemetry.io/docs/zero-code/) ให้ เรายังไม่ได้ลอง

## 3. อ่าน trace ที่พัง

```bash
./fault.sh 2
```

รอ 30 วินาที

```bash
traces '{ status=error && name="POST /links" }' 3
trace <เลข>
```

```console
POST /links                    links       30.6ms |██████████████████████████████| ✗
  GET                          links       28.8ms | ████████████████████████████ | ✗
    GET /check                 checker     26.5ms |  █████████████████████████   | ✗
      ! ValueError: อ่านรายการของ shop.example ไม่ได้
      lookup blocklist         checker     24.3ms |  ███████████████████████     | ✗
        ! ValueError: อ่านรายการของ shop.example ไม่ได้
```

ผู้ใช้เห็น 502 จาก `links` แต่ ✗ **ตัวที่ลึกที่สุดคือต้นเหตุ** ตัวที่อยู่เหนือขึ้นไปแค่ส่งต่อความล้มเหลว ทีม `links` ไม่ต้องเถียงกับทีม `checker` ว่าใครผิด

## 4. รูปแบบที่จำไว้แล้วเห็นปุ๊บรู้ปั๊บ

| ภาพ | แปลว่า | แก้ |
|---|---|---|
| แถบเดียวยาวไม่มีลูก | งานนั้นช้าเอง | ดู query หรือโค้ดตรงนั้น |
| แถบสั้นเรียงเป็นขั้นบันไดหลายสิบแถบ | **N+1** ถามทีละอัน | ถามครั้งเดียว |
| แม่ยาว ลูกสั้น มีช่องว่าง | เวลาหายในแอปเอง เช่น คำนวณ หรือรอ lock | เติม span ในช่วงนั้น |
| ลูกหลายตัวเรียงต่อกันทั้งที่ไม่ขึ้นต่อกัน | ทำทีละอย่าง | ทำพร้อมกัน |
| แถบเท่ากับ timeout พอดี | รอจนหมดเวลา | หาว่าใครไม่ตอบ |

ตัวอย่าง N+1 จากโจทย์ข้อ 5

```console
GET /recent                    links      547.0ms |██████████████████████████████|
  LRANGE                       links        0.3ms |█                             |
  GET                          links        0.2ms |█                             |
  GET                          links        0.3ms |█                             |
  GET                          links        1.4ms | █                            |
  ... GET รวม 50 ครั้ง
  GET                          links        0.5ms |                             █|
```

Redis ตอบในราว 0.4 ms แทบทุกครั้ง ดู metric ของ Redis จะบอกว่าเร็วมาก ซึ่งจริง ปัญหาคือถาม 50 รอบ รอบละราว 11 ms รวมการเดินทาง ระบบปกติใช้ `MGET` ครั้งเดียว

หาแบบนี้ทั้งระบบได้ด้วยการนับ span ใน trace

```bash
traces '{ name="GET /recent" } >> { name="GET" } | count() > 20' 3
```

ส่วนช่องว่างหน้าตาเป็นแบบนี้ มาจากโจทย์ข้อ 7 ที่ request ต้องรอ lock ก่อน

```console
GET /recent                    links      488.0ms |██████████████████████████████|
  LRANGE                       links        1.6ms |                             █|
  MGET                         links        0.5ms |                             █|
```

485 ms แรกไม่มี span ไหนอธิบาย แปลว่าเวลาหายในโค้ดเราเอง ไม่ใช่ใน Redis

## 5. เชื่อมสามสัญญาณ

นี่คือผลตอบแทนของการวาง `trace_id` ไว้ทุกที่ ใน Grafana

| จาก | ไป | กดตรงไหน |
|---|---|---|
| Metric | Trace | จุดบนกราฟ Latency (**exemplar**) |
| Log | Trace | บรรทัด log → ลิงก์ `trace` |
| Trace | Log | ไอคอน log ข้าง span |

Exemplar คือ `trace_id` ของตัวอย่างหนึ่งที่แนบกับ bucket

```console
http_request_duration_seconds_bucket{le="0.5",path="/links"} 23.0 # {trace_id="0383b9e7deefd4470a84d8326ff6bd0b"} 0.47
```

เห็นกราฟพุ่ง กดจุดที่อยู่สูงสุด ได้ trace ของ request ที่ช้าจริง ไม่ต้องเดาหา ต้องเปิด `--enable-feature=exemplar-storage` ที่ Prometheus และแอปต้องส่งแบบ OpenMetrics

## 6. Collector อยู่ตรงกลางทำไม

แอปส่งตรงไป Tempo ก็ได้ แต่มี [Collector](https://opentelemetry.io/docs/collector/) คั่นแล้วได้

- เปลี่ยนที่เก็บโดยไม่แตะแอป
- ตัดข้อมูลลับ เติมข้อมูล เช่นชื่อ cluster
- พักและลองใหม่เมื่อปลายทางล่ม
- เลือกว่าจะเก็บอะไร

[`collector.yaml`](../../labs/observability/collector.yaml) มีโครงเดียวเสมอ: **receivers → processors → exporters** ต่อกันใน `service.pipelines`

> **ตัวอย่างในอินเทอร์เน็ตจำนวนมากเก่าแล้ว** ตอนทำ lab นี้เราใช้ `batch` processor และ `otlphttp` ตามที่เคยใช้กัน รุ่น 0.167 เตือนว่าเลิกแนะนำทั้งคู่ ให้ใช้การรวมชุดที่ exporter (`sending_queue.batch`) และชื่อ `otlp_http` อ่าน log ตอนเปิดครั้งแรกทุกครั้งที่อัปเกรด

## 7. Sampling: ไม่ต้องเก็บทุกอัน

trace ที่ปกติหนึ่งล้านอันเหมือนกันหมด เก็บไว้ทำไม

| แบบ | ตัดสินเมื่อ | ข้อดี | ข้อเสีย |
|---|---|---|---|
| **Head** | ตอนเริ่ม สุ่มเช่น 10% | ถูก ง่าย | อันที่พังอาจถูกทิ้ง |
| **Tail** | หลังจบ ดูผลแล้วตัดสิน | เก็บอันที่พังหรือช้าได้ครบ | Collector ต้องจำทุก span ระหว่างรอ |

lab มี [tail sampling](../../labs/observability/collector-sampling.yaml) ให้ลอง เก็บทุกอันที่พังหรือช้ากว่า 300 ms ที่เหลือ 10%

```bash
export COLLECTOR_EXTRA=/etc/otel/sampling.yaml
./fault.sh 2
```

ผลที่เราวัด

| | ก่อน | หลัง |
|---|---|---|
| span ที่เก็บต่อวินาที | 58 | **9.5** |
| trace ที่พังที่ยังหาเจอ | – | **18 จาก 18** |
| trace ปกติที่ยังหาเจอ | – | 14 จาก 100 |

ใช้ที่เก็บหนึ่งในหก โดยไม่เสีย trace ที่อยากดูเลย

สองเรื่องที่ต้องรู้ก่อนใช้จริง

- มี Collector หลายตัว span ของ trace เดียวกันต้องไปถึงตัวเดียวกัน ต้องมีอีกชั้นที่แบ่งตาม `trace_id` ([เอกสาร](https://opentelemetry.io/docs/concepts/sampling/))
- **อย่านับจำนวน request จาก trace ที่สุ่มแล้ว** ใช้ metric

เลิกใช้

```bash
unset COLLECTOR_EXTRA
./fault.sh reset
```

## แบบฝึก

1. เติม span ชื่อ `save link` ครอบสามคำสั่ง Redis ใน `links.py` แล้ว build ใหม่ เทียบภาพก่อนและหลัง
2. เปิด `./fault.sh 1` หา trace ที่ช้ากว่า 1 วินาที แล้วตอบว่าตัวการคือ span ไหน ใช้เวลาหาเท่าไร
3. ลบบรรทัด `RequestsInstrumentor().instrument()` แล้ว build ใหม่ trace เปลี่ยนไปอย่างไร เพราะอะไร
4. เปลี่ยนกฎ sampling ให้เก็บทุก trace ของ `/recent` ด้วย

<details><summary>แนวตอบ</summary>

1. สามแถบถูกรวมใต้แม่ใหม่ อ่านง่ายขึ้นเมื่อ trace ยาว
2. `traces '{ name="POST /links" && duration > 1s }' 1` ตัวการคือ `lookup blocklist` ใน `checker`
3. ขาดเป็นสอง trace เพราะไม่มีใครใส่ header `traceparent` ตอนเรียก `checker`
4. เพิ่ม policy แบบ `string_attribute` ที่ `http.route` หรือ `http.target` ตามชื่อที่เห็นใน span จริง
</details>

## เช็กความเข้าใจ

1. trace ใน production หยุดที่ API gateway ไม่ไปต่อ สงสัยอะไร
2. ใส่ `user_id` เป็น attribute ของ span ได้ไหม ทั้งที่เป็น label ของ metric ไม่ได้
3. เก็บ 1% แบบ head sampling แล้วลูกค้าแจ้งว่าพังพร้อม `trace_id` แต่หาไม่เจอ แก้อย่างไร

<details><summary>เฉลย</summary>

1. gateway หรือ service ถัดไปไม่ส่งต่อ `traceparent`
2. ได้ เพราะไม่ได้สร้างเส้นใหม่ต่อค่า แต่ต้องดูเรื่องข้อมูลส่วนบุคคล
3. ใช้ tail sampling ที่เก็บอันที่พังทั้งหมด ระหว่างนี้ใช้ `trace_id` ค้นใน log แทนได้
</details>

## อ่านต่อ

- [OpenTelemetry: Traces](https://opentelemetry.io/docs/concepts/signals/traces/) · [Sampling](https://opentelemetry.io/docs/concepts/sampling/) · [Collector](https://opentelemetry.io/docs/collector/)
- [TraceQL](https://grafana.com/docs/tempo/latest/traceql/)

[← 10.5](5-logs.md) · [↑ บทที่ 10](../10-observability-sre.md) · [ถัดไป: 10.7 SLO →](7-slo.md)
