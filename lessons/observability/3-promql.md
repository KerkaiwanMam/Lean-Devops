# 10.3 PromQL: ถามให้ได้คำตอบที่ถูก

**จบตอนนี้ทำได้:** เขียน query ของ traffic, error และ latency เองได้ และรู้ว่าตัวเลขแบบไหนหลอกเรา

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [10.2](2-metrics.md)

พิมพ์ตามได้ที่ <http://localhost:9090> หรือใช้ `q '...'` ใน terminal หลัง `. ./lib.sh`

## 1. เลือกเส้น

```promql
http_requests_total{service="links", code=~"5.."}
```

`=` ตรงกัน, `!=` ไม่ตรง, `=~` ตรงตาม regex (ต้องตรงทั้งคำ), `!~` ไม่ตรง regex

ได้ค่า **ณ ตอนนี้** ของทุกเส้นที่ตรง เรียก instant vector เติม `[1m]` ต่อท้ายจะได้ค่าย้อนหลัง 1 นาทีของแต่ละเส้น เรียก range vector เอาไปวาดกราฟตรง ๆ ไม่ได้ ต้องส่งให้ฟังก์ชันก่อน

## 2. Counter ต้องผ่าน `rate` เสมอ

```bash
q 'http_requests_total{service="links",path="/recent"}'
```

```console
code=200 path=/recent service=links	36
```

36 แปลว่าอะไร แปลไม่ได้ มันคือยอดตั้งแต่แอปเปิด ซึ่งไม่รู้ว่าเมื่อไร

```bash
q 'rate(http_requests_total{service="links",path="/recent"}[1m])'
q 'increase(http_requests_total{service="links",path="/recent"}[1m])'
```

```console
code=200 path=/recent service=links	1.66
code=200 path=/recent service=links	99.6
```

`rate` คือต่อวินาที `increase` คือรวมทั้งช่วง เป็นค่าเดียวกันคูณ 60

**ทำไม 99.6 ไม่ใช่จำนวนเต็ม** Prometheus มีค่าแค่ทุก 5 วินาที จุดแรกกับจุดสุดท้ายไม่ตรงขอบของช่วงพอดี จึงต่อเส้นออกไปให้เต็มช่วง เป็นค่าประมาณ **อย่าใช้ออกใบเสร็จ**

**แอปเปิดใหม่ counter เริ่มที่ 0** `rate` รู้จักและชดเชยให้ ขอแค่ใช้ `rate` **ก่อน** `sum` เสมอ

```promql
sum(rate(http_requests_total[5m]))    # ถูก
rate(sum(http_requests_total)[5m:])   # ผิด: มองไม่เห็นว่าเส้นไหนเริ่มใหม่
```

## 3. ช่วงเวลาสั้นเกินไปไม่ได้อะไรเลย

```bash
q 'rate(http_requests_total{service="links",path="/recent"}[5s])'
```

ไม่มีผลลัพธ์ และ**ไม่มี error** `rate` ต้องการอย่างน้อย 2 จุด แต่เราดึงทุก 5 วินาที ในช่วง 5 วินาทีจึงมีจุดเดียว

กฎที่ใช้กัน: **ช่วงอย่างน้อย 4 เท่าของรอบดึง** รอบ 15 วินาทีใช้ `[1m]` ขึ้นไป พลาดไปหนึ่งครั้งก็ยังคำนวณได้ ใน Grafana ใช้ `$__rate_interval` ซึ่งเลือกให้

## 4. รวมกลุ่ม

```promql
sum by (path, code) (rate(http_requests_total{service="links"}[1m]))
```

`sum by (...)` เก็บ label ที่ระบุ ทิ้งที่เหลือ มี `avg`, `max`, `count`, `topk(3, ...)` ด้วย

**อัตรา error** คือหารกัน

```promql
  sum(rate(http_requests_total{service="links",code=~"5.."}[5m]))
/
  sum(rate(http_requests_total{service="links"}[5m]))
```

## 5. กับดัก: ไม่มี error ไม่เท่ากับ 0

ถ้ายังไม่เคยมี 5xx เลย ตัวตั้งไม่มีเส้นไหนให้รวม ผลคือ**ว่าง** ไม่ใช่ 0 กราฟขาดหาย และ alert ที่เทียบค่าก็ไม่มีอะไรให้เทียบ

**และ error ชุดแรกอาจหายไปเลย** `rate` คิดจากผลต่าง เส้นที่เพิ่งเกิดมาพร้อมค่า 6 ไม่มีค่าก่อนหน้าให้ลบ จึงนับเป็น 0

แก้ที่ต้นทาง ให้เส้นมีตั้งแต่แอปเปิด

```python
for bad in (500, 502, 503):
    REQUESTS.labels("/links", bad)      # สร้างเส้นที่ค่า 0
```

และกันไว้ใน query ด้วย `or vector(0)`

```promql
(sum(rate(http_requests_total{service="links",code=~"5.."}[5m])) or vector(0)) / sum(rate(http_requests_total{service="links"}[5m]))
```

ใช้ `or vector(0)` อย่างมีสติ ถ้าทั้ง metric หายเพราะแอปตาย มันจะเปลี่ยน "ไม่รู้" เป็น "ไม่มี error" ในตัวอย่างนี้ตัวหารยังว่างอยู่ ผลรวมจึงว่าง ซึ่งถูกแล้ว

## 6. ค่าเฉลี่ยหลอกเรา

เปิดโจทย์ที่ทำให้ `/recent` ช้าเป็น 0.55 วินาที หน้านี้เป็นราว 10% ของ traffic

```bash
./fault.sh 5
```

รอหนึ่งนาที แล้วถามแต่ละแบบ

| ถาม | ได้ |
|---|---|
| ค่าเฉลี่ย | 0.064 วินาที |
| p50 | 0.004 วินาที |
| p90 | 0.55 วินาที |
| p95 | 0.77 วินาที |

ค่าเฉลี่ย 64 ms ฟังดูดี ทั้งที่**ไม่มี request ไหนใช้เวลา 64 ms เลย** มีแต่เร็วมากกับช้ามาก p50 บอกว่าครึ่งหนึ่งสบายดี p95 บอกว่ามีคนเดือดร้อน

```promql
histogram_quantile(0.95,
  sum by (le, path) (rate(http_request_duration_seconds_bucket{service="links"}[1m])))
```

อ่านจากข้างใน: อัตราของแต่ละ bucket → รวมโดย**เก็บ `le` ไว้** (ขอบของ bucket) → หา percentile แยก `path` แล้วตัวการโผล่ทันที

```console
path=/links	0.037
path=/links/<link_id>	0.005
path=/recent	0.975
```

**ห้ามเฉลี่ย percentile** p95 ของเครื่อง A คือ 0.1 เครื่อง B คือ 0.9 รวมกันไม่ใช่ 0.5 ต้องรวม bucket ก่อนแล้วค่อยหา

ถ้ามีเป้าแน่นอน ถามเป็นสัดส่วนตรง ๆ แม่นกว่า percentile

```promql
sum(rate(http_request_duration_seconds_bucket{service="links",le="0.3"}[5m]))
/ sum(rate(http_request_duration_seconds_count{service="links"}[5m]))
```

```bash
./fault.sh reset
```

## 7. คำสั่งที่ใช้บ่อย

| อยากรู้ | PromQL |
|---|---|
| เป้าไหนดึงไม่ได้ | `up == 0` |
| metric นี้หายไปเลยไหม | `absent(up{service="links"} == 1)` |
| เปิดใหม่กี่ครั้งใน 10 นาที | `changes(process_start_time_seconds[10m])` |
| disk จะเต็มใน 4 ชั่วโมงไหม | `predict_linear(node_filesystem_avail_bytes[1h], 4*3600) < 0` |
| เทียบกับเมื่อวาน | `rate(x[5m]) / rate(x[5m] offset 1d)` |
| สูงสุดใน 1 ชั่วโมงของค่าที่คำนวณ | `max_over_time(sum(rate(x[5m]))[1h:1m])` |

`predict_linear` กับ `offset 1d` ยังไม่ได้ลองใน lab เพราะต้องมีข้อมูลนานกว่านี้และมี `node_exporter`

## 8. Recording rule

query ที่หนักหรือใช้หลายที่ ให้ Prometheus คำนวณเก็บไว้เป็น metric ใหม่

```yaml
- record: slo:errors:ratio_rate5m
  expr: sum(rate(http_requests_total{service="links",code=~"5.."}[5m])) / sum(rate(...))
```

ชื่อตาม[ธรรมเนียม](https://prometheus.io/docs/practices/rules/) `ระดับ:metric:การคำนวณ` ประโยชน์อีกข้อคือ dashboard กับ alert ใช้สูตรเดียวกัน ตัวเลขจึงไม่เถียงกันเอง

## แบบฝึก

เขียนเองก่อนดู

1. request ต่อวินาทีของ `links` แยกตามรหัส
2. สัดส่วนที่ `checker` ตอบเร็วกว่า 25 ms
3. หน้าไหนถูกเรียกมากที่สุด 2 อันดับ
4. จำนวน request ที่ผู้ใช้เจอว่าล้มเหลวใน 10 นาที (`user_requests_total`)
5. query ตรวจว่า `links` ถูกเปิดใหม่ในชั่วโมงที่ผ่านมาไหม

<details><summary>แนวตอบ</summary>

```promql
sum by (code)(rate(http_requests_total{service="links"}[1m]))

sum(rate(http_request_duration_seconds_bucket{service="checker",le="0.025"}[5m]))
  / sum(rate(http_request_duration_seconds_count{service="checker"}[5m]))

topk(2, sum by (path)(rate(http_requests_total{service="links"}[5m])))

sum(increase(user_requests_total{result="bad"}[10m]))

changes(process_start_time_seconds{service="links"}[1h]) > 0
```
</details>

## เช็กความเข้าใจ

1. กราฟ `http_requests_total` ตกลงเป็น 0 กลางวันแสก ๆ เกิดอะไร ผู้ใช้กระทบไหม
2. alert `error_rate > 0.01` ไม่เคยดังเลยตั้งแต่ติดตั้ง ตรวจอะไรก่อน
3. ทำไม `sum(rate())` ไม่ใช่ `rate(sum())`

<details><summary>เฉลย</summary>

1. แอปเปิดใหม่ counter จึงเริ่มที่ 0 บอกเรื่องผู้ใช้ไม่ได้ ให้ดู `rate` กับ error
2. query คืนค่าอะไรไหม อาจว่างเพราะไม่มีเส้น 5xx, ชื่อ label ผิด หรือช่วงสั้นกว่ารอบดึง ลองทำให้พังจริงหนึ่งครั้ง
3. `rate` ต้องเห็นแต่ละเส้นเพื่อรู้ว่าเส้นไหนเริ่มนับใหม่ รวมก่อนแล้วการเริ่มใหม่ของเครื่องเดียวจะดูเหมือน traffic ผิดปกติ
</details>

## อ่านต่อ

- [Querying basics](https://prometheus.io/docs/prometheus/latest/querying/basics/) · [Functions](https://prometheus.io/docs/prometheus/latest/querying/functions/) · [Recording rules](https://prometheus.io/docs/practices/rules/)

[← 10.2](2-metrics.md) · [↑ บทที่ 10](../10-observability-sre.md) · [ถัดไป: 10.4 Dashboard →](4-dashboard.md)
