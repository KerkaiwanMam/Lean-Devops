# 10.2 Metric: ให้แอปนับตัวเอง

**จบตอนนี้ทำได้:** ใส่ metric ในแอปเลือกชนิดถูก ตั้งชื่อถูก และไม่ทำให้ Prometheus ล้มเพราะ label

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [10.1](1-start.md)

## 1. metric หน้าตาเป็นอย่างไร

เป็นหน้าเว็บธรรมดา

```bash
curl -s localhost:8080/metrics | grep '^http_requests_total'
```

```console
http_requests_total{code="500",path="/links"} 0.0
http_requests_total{code="502",path="/links"} 0.0
http_requests_total{code="201",path="/links"} 812.0
```

แต่ละบรรทัดคือหนึ่ง **time series**: ชื่อ, **label** ในปีกกา และค่า ณ ตอนนี้

**Prometheus เป็นฝ่ายมาดึง** (pull) ตาม [`prometheus.yml`](../../labs/observability/prometheus/prometheus.yml)

```yaml
scrape_configs:
  - job_name: app
    static_configs:
      - { targets: ["links:8080"], labels: { service: links } }
```

ข้อดีที่ได้ฟรีคือดึงไม่ได้ก็รู้ทันที มี metric ชื่อ `up` เป็น 0 ถ้าให้แอปส่งเอง ความเงียบแปลได้สองอย่าง คือไม่มีอะไรเกิดขึ้น หรือแอปตายไปแล้ว

ดูเป้าทั้งหมดที่ <http://localhost:9090/targets>

## 2. สี่ชนิด

| ชนิด | พฤติกรรม | ใช้กับ | ตัวอย่างใน lab |
|---|---|---|---|
| **Counter** | มีแต่เพิ่ม เริ่มที่ 0 ใหม่เมื่อแอปเปิดใหม่ | จำนวน request, error, byte | `http_requests_total` |
| **Gauge** | ขึ้นลงได้ | memory, คิว, จำนวนที่กำลังทำ | `http_requests_in_progress` |
| **Histogram** | นับว่าค่าตกในช่วงไหนกี่ครั้ง | เวลาตอบ, ขนาด | `http_request_duration_seconds` |
| **Summary** | แอปคำนวณ percentile เอง | ของเก่า รวมข้ามเครื่องไม่ได้ | – |

เลือกด้วยคำถามเดียว: **ถ้าพลาดการดึงไปหนึ่งครั้ง ข้อมูลหายไหม** ถ้าใช้ gauge เก็บ "จำนวน error ในนาทีนี้" พลาดแล้วหายเลย counter ไม่หาย เพราะค่าครั้งถัดไปรวมไว้แล้ว

## 3. ใส่ในแอป

จาก [`telemetry.py`](../../labs/observability/app/telemetry.py)

```python
REQUESTS = Counter("http_requests_total", "จำนวน request", ["path", "code"])
DURATION = Histogram("http_request_duration_seconds", "เวลาที่ใช้ตอบ", ["path"],
                     buckets=[0.005, 0.01, 0.025, 0.05, 0.1, 0.2, 0.3, 0.5, 1, 2.5, 5])

@app.after_request
def finish(response):
    path = request.url_rule.rule if request.url_rule else "unmatched"   # "/links/<link_id>"
    REQUESTS.labels(path, response.status_code).inc()
    DURATION.labels(path).observe(seconds)
```

สี่เรื่องที่ตั้งใจ

- **ชื่อมีหน่วย และเป็นหน่วยฐาน** วินาที ไม่ใช่มิลลิวินาที, byte ไม่ใช่ MB และ counter ลงท้าย `_total` ตาม[ข้อแนะนำของ Prometheus](https://prometheus.io/docs/practices/naming/)
- **ไม่นับ `/healthz` กับ `/metrics`** ระบบเรียกเองถี่ ๆ และตอบเร็วเสมอ นับรวมแล้วตัวเลขจะดูดีเกินจริง
- **มี bucket ที่ 0.3 พอดี** เพราะเป้าของเราคือ 0.3 วินาที ตอน 10.7 จะใช้
- **ใช้รูปแบบ route ไม่ใช่ URL จริง** ข้อนี้สำคัญที่สุด อยู่ในหัวข้อถัดไป

## 4. Cardinality: วิธีทำ Prometheus ล้ม

**Cardinality** คือจำนวน time series ทั้งหมด ได้จากค่า label ทุกแบบคูณกัน Prometheus เก็บเส้นที่กำลังใช้ไว้ใน memory จึงเป็นตัวที่กำหนดราคา

ลองทำผิด ให้แอปใช้ URL จริงเป็น label

```bash
LINKS_FAULT=rawpath docker compose up -d links
```

```bash
q 'scrape_samples_scraped{service="links"}'
```

ผลที่เราวัด โดยผู้ใช้ยังเท่าเดิมคือ 20 ครั้ง/วินาที

| เวลา | จำนวนเส้นจากแอปเดียว | ขนาดหน้า `/metrics` |
|---|---|---|
| ก่อนทำ | 75 | 7 kB |
| 20 วินาที | 2,421 | 211 kB |
| 40 วินาที | 3,900 | 330 kB |
| 60 วินาที | 5,158 | 423 kB |

ลิงก์ใหม่หนึ่งอันสร้างเส้นใหม่ราว 14 เส้น (histogram 11 bucket บวก `+Inf`, ผลรวม, จำนวน และ counter อีกหนึ่ง) และไม่มีวันลดจนกว่าแอปจะเปิดใหม่ คืนเดียวก็มากพอจะทำให้ Prometheus memory หมด ซึ่งแปลว่าตาบอดทั้งบริษัท เพราะแอปเดียว

กลับเป็นปกติ

```bash
docker compose up -d links
```

**ห้ามเป็น label:** user ID, email, URL เต็ม, `trace_id`, ข้อความ error, เวลา, ที่อยู่ IP ของลูกค้า

**ถามก่อนใส่ทุกครั้ง:** ค่านี้มีได้กี่แบบ ถ้าตอบเป็นตัวเลขไม่ได้ อย่าใส่ อยากรู้รายคนให้ไปอยู่ใน log หรือ trace

หาตัวการเมื่อเกิดแล้ว

```promql
topk(5, count by (__name__)({__name__=~".+"}))
```

ตั้งเพดานกันไว้ได้ด้วย `sample_limit` ใน `scrape_configs` เกินแล้ว Prometheus ทิ้งการดึงครั้งนั้นทั้งหมด เสียแอปเดียว ดีกว่าเสียทั้งระบบ

## 5. Histogram เดาได้แค่เท่าที่ bucket ละเอียด

Histogram ไม่ได้จำเวลาจริง จำแค่ว่า "ไม่เกิน 0.5 วินาทีกี่ครั้ง ไม่เกิน 1 วินาทีกี่ครั้ง"

เราเปิดโจทย์ที่ทำให้ `/recent` ใช้เวลาราว 0.55 วินาทีทุกครั้ง แล้วถาม p95 จากสองที่

| แหล่ง | p95 |
|---|---|
| คำนวณจากเวลาจริงใน log | **0.546 วินาที** |
| `histogram_quantile` ของ Prometheus | **0.975 วินาที** |

ต่างกันเกือบเท่าตัว และไม่ใช่บั๊ก ทุกครั้งตกในช่อง 0.5–1 วินาที Prometheus ไม่รู้ว่าอยู่ตรงไหนในช่อง จึงเฉลี่ยให้กระจายเท่า ๆ กัน

สิ่งที่ต้องจำ

- **วาง bucket ให้ตรงกับเป้า** คำถามว่า "เกิน 0.3 วินาทีกี่เปอร์เซ็นต์" จะตอบได้เป๊ะ เพราะนับไว้ตรงนั้นพอดี
- percentile ใช้ดูแนวโน้ม อย่าเอาทศนิยมไปเถียงกัน
- **Native histogram** แบ่งช่องเองละเอียดกว่าและเก็บถูกกว่า Prometheus [แนะนำให้ใช้ถ้าใช้ได้](https://prometheus.io/docs/practices/histograms/) แต่ยังต้องดูว่าไลบรารีของภาษาที่ใช้รองรับหรือยัง เอกสารระบุว่ายังมีน้อย

## 6. โปรแกรมที่เราไม่ได้เขียน

Redis ไม่มี `/metrics` ใช้ **exporter** คือโปรแกรมเล็ก ๆ ที่ไปถามแล้วแปลงให้

| เฝ้าอะไร | Exporter |
|---|---|
| เครื่อง Linux | `node_exporter` |
| Redis, PostgreSQL, MySQL | `redis_exporter`, `postgres_exporter`, `mysqld_exporter` |
| เว็บจากภายนอก | `blackbox_exporter` |
| วัตถุใน Kubernetes | `kube-state-metrics` (ตอน 10.9) |

**งานที่รันแล้วจบ** เช่น backup ทุกคืน Prometheus มาดึงไม่ทัน ให้ส่งไปที่ [Pushgateway](https://prometheus.io/docs/practices/pushing/) โดยส่ง **เวลาที่สำเร็จครั้งล่าสุด** แล้ว alert เมื่อนานเกินไป อย่าส่งแค่ "ล้มเหลว" เพราะงานที่ไม่ได้เริ่มเลยจะไม่ส่งอะไรมา

## แบบฝึก

1. เพิ่ม counter `links_created_total` ที่มี label `result` (`ok`, `unsafe`, `error`) ใน `links.py` แล้ว `docker compose up -d --build links` และดูใน Prometheus
2. ทีมขอให้เพิ่ม label `customer_id` มีลูกค้า 20,000 ราย histogram ของเรามี 3 path คำนวณจำนวนเส้น แล้วเสนอทางอื่น
3. ใส่ `sample_limit: 1000` ให้ job `app` เปิด `rawpath` อีกครั้ง ดูว่า `up` กับ `/targets` บอกว่าอะไร
4. เขียนชื่อ metric ให้ถูก: เวลา backup เป็นนาที, จำนวนอีเมลที่ส่ง, ขนาดคิว

<details><summary>แนวตอบ</summary>

1. นิยามนอกฟังก์ชัน `create_app` แล้ว `.labels("ok").inc()` ตามผล
2. 20,000 × 3 × 14 = 840,000 เส้นจากแอปตัวเดียว ให้ใส่ `customer_id` ใน log หรือเป็น attribute ของ trace หรือทำ label `tier` ที่มีไม่กี่ค่า
3. `up` เป็น 0 และหน้า targets บอก `sample limit exceeded` ข้อมูลของแอปนั้นหายทั้งหมดจนกว่าจะแก้
4. `backup_duration_seconds`, `emails_sent_total`, `queue_length`
</details>

## เช็กความเข้าใจ

1. อุณหภูมิเครื่อง, จำนวนครั้งที่ login ผิด, ขนาดไฟล์ที่อัปโหลด ใช้ชนิดไหน
2. ทำไมการดึง (pull) ทำให้รู้ว่าแอปตาย
3. p95 ขึ้นจาก 0.48 เป็น 0.95 วินาทีทันที โดยผู้ใช้ไม่รู้สึกว่าต่าง อธิบายได้อย่างไร

<details><summary>เฉลย</summary>

1. Gauge, counter, histogram
2. Prometheus รู้ว่าควรมีใครบ้าง ดึงไม่ได้จึงเป็น `up == 0` ไม่ใช่แค่เงียบ
3. เวลาจริงอาจขยับจาก 0.49 เป็น 0.51 ข้ามขอบ bucket 0.5 แล้วค่าที่ประมาณกระโดดไปใกล้ 1
</details>

## อ่านต่อ

- [Instrumentation](https://prometheus.io/docs/practices/instrumentation/) · [Metric types](https://prometheus.io/docs/concepts/metric_types/) · [Histograms and summaries](https://prometheus.io/docs/practices/histograms/)

[← 10.1](1-start.md) · [↑ บทที่ 10](../10-observability-sre.md) · [ถัดไป: 10.3 PromQL →](3-promql.md)
