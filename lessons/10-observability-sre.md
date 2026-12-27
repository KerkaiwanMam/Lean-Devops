# บทที่ 10: Observability และ SRE

**เป้าหมาย:** รู้ว่าผู้ใช้เดือดร้อนก่อนที่ผู้ใช้จะมาบอก และหาสาเหตุได้จากข้อมูล

## 10.1 สัญญาณหลัก

| สัญญาณ | ตอบคำถาม | เครื่องมือ |
|---|---|---|
| Metrics | เกิดอะไรขึ้น มากแค่ไหน | Prometheus, Grafana |
| Traces | ช้าหรือพังที่ service ไหน | Tempo, Jaeger |
| Logs | รายละเอียดของเหตุการณ์นั้น | Loki, Elasticsearch |

ลำดับการใช้: metric แจ้งเตือน → trace ชี้จุด → log อธิบายสาเหตุ จะทำได้ต้องมี `trace_id` ใน log

[OpenTelemetry](https://opentelemetry.io/docs/) เป็นมาตรฐานกลางสำหรับสร้างและส่งข้อมูลเหล่านี้ **ไม่ใช่ที่เก็บหรือหน้าจอแสดงผล** ใส่ครั้งเดียวแล้วส่งไป backend ไหนก็ได้ ส่วนสัญญาณ profiles เพิ่งเข้าสู่ public alpha เมื่อมีนาคม 2026 ([ประกาศ](https://opentelemetry.io/blog/2026/profiles-alpha/)) ยังไม่ต้องรีบเรียน

## 10.2 วัดอะไร: Four Golden Signals

ถ้าวัดได้แค่ 4 อย่าง ให้วัดสิ่งนี้ ([Google SRE](https://sre.google/sre-book/monitoring-distributed-systems/)):

- **Latency** แยกของ request ที่สำเร็จกับล้มเหลว เพราะ error ที่ตอบเร็วทำให้ค่าเฉลี่ยดูดีเกินจริง
- **Traffic** ปริมาณการใช้งาน
- **Errors** อัตราที่ล้มเหลว
- **Saturation** ทรัพยากรที่ตึงที่สุดใกล้เต็มแค่ไหน

ดู latency เป็น percentile (p95, p99) ไม่ใช่ค่าเฉลี่ย

## 10.3 Prometheus

- ใช้วิธี **pull** ไปดึงจาก `/metrics` ของแต่ละเป้าหมาย จึงรู้ด้วยว่าเป้าหมายหายไป (metric `up`)
- counter มีแต่เพิ่ม ต้องใช้คู่กับ `rate()` เสมอ
- label แต่ละชุดคือ time series ใหม่ **ห้ามใส่ user ID หรือ URL เต็มเป็น label**

```promql
# อัตรา error ในช่วง 5 นาที
sum(rate(http_requests_total{code=~"5.."}[5m]))
/
sum(rate(http_requests_total[5m]))
```

## 10.4 SLI, SLO และ error budget

- **SLI** สิ่งที่วัด เช่น สัดส่วน request ที่สำเร็จ
- **SLO** เป้าหมาย เช่น 99.9% ใน 30 วัน
- **Error budget** ส่วนที่ยอมให้พลาดได้ = 100% − SLO

99.9% ใน 30 วัน เท่ากับล่มทั้งระบบได้ประมาณ **43 นาที** ถ้ามี 3 ล้าน request ก็พลาดได้ 3,000 ครั้ง

Google มองว่าเป้า 100% แทบไม่เคยเหมาะสม error budget เปลี่ยนการเถียงว่า "ปล่อยได้หรือยัง" เป็นตัวเลข: งบเหลือก็ปล่อยต่อ งบหมดก็หยุดแล้วไปแก้ความเสถียร ([Embracing risk](https://sre.google/sre-book/embracing-risk/)) ต้องเขียนข้อตกลงนี้ไว้ล่วงหน้า

## 10.5 Alert ที่ดี

**ปลุกคนด้วยอาการที่ผู้ใช้เจอ ไม่ใช่สาเหตุ** CPU 90% โดยผู้ใช้ไม่เดือดร้อน ให้อยู่บน dashboard ก็พอ ([Prometheus](https://prometheus.io/docs/practices/alerting/))

SRE Workbook แนะนำให้ alert ตาม **burn rate** คือความเร็วที่ใช้ error budget โดยดูสองช่วงเวลาคู่กัน ([Alerting on SLOs](https://sre.google/workbook/alerting-on-slos/))

| ช่วงยาว | ช่วงสั้น | Burn rate | ใช้งบไป | การตอบสนอง |
|---|---|---|---|---|
| 1 ชม. | 5 นาที | 14.4 | 2% | ปลุกคน |
| 6 ชม. | 30 นาที | 6 | 5% | ปลุกคน |
| 3 วัน | 6 ชม. | 1 | 10% | เปิด ticket |

ช่วงสั้นทำให้ alert หยุดเร็วเมื่อปัญหาจบ ค่าเหล่านี้เป็นจุดเริ่มต้น ให้ปรับตาม service

```promql
# SLO 99.9%: ปลุกเมื่อ burn rate เกิน 14.4 ทั้งสองช่วง
(
  sum(rate(http_requests_total{code=~"5.."}[1h])) / sum(rate(http_requests_total[1h])) > 14.4 * 0.001
)
and
(
  sum(rate(http_requests_total{code=~"5.."}[5m])) / sum(rate(http_requests_total[5m])) > 14.4 * 0.001
)
```

ทุก alert ต้องมี **runbook** บอกว่าให้ทำอะไร ถ้าเขียนไม่ได้ แปลว่ายังไม่ควรปลุกคน

## 10.6 Incident และ postmortem

ระหว่างเกิดเหตุ ให้ **หยุดความเสียหายก่อนหาสาเหตุ** ซึ่งมักหมายถึง rollback Google ใช้หลัก 3C คือ coordinate, communicate, control ([Incident management guide](https://sre.google/resources/practices-and-processes/incident-management-guide/))

หลังเหตุการณ์ ให้เขียน postmortem แบบ **blameless** ถามว่า *อะไร* ผิดพลาด ไม่ใช่ *ใคร* ([Postmortem culture](https://sre.google/workbook/postmortem-culture/)) "คนทำพลาด" ไม่ใช่สาเหตุสุดท้าย ให้ถามต่อว่าทำไมระบบถึงยอมให้พลาดได้

โครงเอกสาร: ผลกระทบ → timeline → สาเหตุ → อะไรช่วยไว้ → งานแก้ไขที่มีผู้รับผิดชอบและกำหนดเสร็จ

## 10.7 Toil

**Toil** คืองานมือที่ทำซ้ำ ไม่เพิ่มคุณค่าถาวร และโตตามขนาดระบบ Google จำกัดงาน operations ของทีม SRE ไว้ไม่เกิน 50% ของเวลา ([Eliminating toil](https://sre.google/workbook/eliminating-toil/)) ให้จดก่อนว่าอะไรกินเวลามากที่สุด แล้วค่อยเขียนระบบอัตโนมัติ

## Lab

1. ติดตั้ง `kube-prometheus-stack` ใน kind แล้วให้ดึง metric จาก `demo`
2. ทำ dashboard หน้าเดียวที่มี golden signals ครบ 4 ตัว
3. ตั้ง SLO 99.9% และ alert จากหัวข้อ 10.5
4. ใส่ OpenTelemetry ให้เห็น trace ตั้งแต่ request จนถึง Redis
5. **ทำให้พัง:** ให้แอปตอบ 500 แบบสุ่ม 5% จับเวลาตั้งแต่เริ่มพังจน alert ดัง แล้วเขียน postmortem จริงหนึ่งฉบับ

## เช็กความเข้าใจ

1. Golden signals มีอะไรบ้าง
2. SLO 99.5% ใน 30 วัน มี error budget กี่ชั่วโมง
3. ทำไมต้องใช้สองช่วงเวลาใน burn rate alert

<details><summary>เฉลย</summary>

1. Latency, Traffic, Errors, Saturation
2. 720 × 0.005 = 3.6 ชั่วโมง
3. ช่วงยาวยืนยันว่ากระทบงบจริง ช่วงสั้นยืนยันว่ายังเกิดอยู่ จึงไม่ดังค้างหลังแก้แล้ว
</details>

## แหล่งเรียน

- [Site Reliability Engineering](https://sre.google/sre-book/table-of-contents/) และ [The Site Reliability Workbook](https://sre.google/workbook/table-of-contents/): อ่านออนไลน์ฟรี เริ่มที่บท Monitoring และ Implementing SLOs
- [Prometheus: Overview](https://prometheus.io/docs/introduction/overview/)

[← ก่อนหน้า](09-gitops.md) · [ถัดไป: DevSecOps →](11-devsecops.md)
