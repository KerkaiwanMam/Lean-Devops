# 10.8 Alert ที่ปลุกแล้วคุ้ม

**จบตอนนี้ทำได้:** เขียน alert ตาม burn rate ทดสอบโดยไม่ต้องรอระบบพัง ส่งให้ถูกคน และลด alert ที่ไม่มีใครอ่าน

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [10.7](7-slo.md)

alert ที่ดังทุกวันโดยไม่มีอะไรต้องทำ สอนให้คนกดปิดโดยไม่อ่าน แล้ววันที่เรื่องจริงมาก็ถูกกดปิดไปด้วย

## 1. ปลุกคนเมื่อไร

ทุก alert ที่ปลุกคนต้องตอบ "ใช่" ครบสามข้อ

1. ผู้ใช้เดือดร้อนอยู่ หรือกำลังจะเดือดร้อนแน่ ๆ
2. ต้องทำ**ตอนนี้** รอเช้าไม่ได้
3. มีสิ่งที่คนทำได้

ไม่ครบ ก็ไม่ใช่เรื่องปลุก

| ระดับ | ไปที่ไหน | ตัวอย่าง |
|---|---|---|
| **page** | โทรศัพท์ ปลุกได้ | ผู้ใช้ได้ error |
| **ticket** | รายการงาน ดูในเวลาทำการ | disk จะเต็มใน 4 วัน, ดึง metric ไม่ได้ |
| ไม่ต้อง alert | dashboard | CPU 90% แต่ผู้ใช้ปกติ |

Prometheus แนะนำเหมือนกันว่า[เตือนที่อาการ ไม่ใช่สาเหตุ](https://prometheus.io/docs/practices/alerting/) สาเหตุมีร้อยแบบและเดาไม่หมด อาการมีไม่กี่แบบ

## 2. ทำไม "error เกิน 1% ให้เตือน" ไม่พอ

- ช่วงสั้น (1 นาที): สะดุดแป๊บเดียวก็ปลุก
- ช่วงยาว (1 ชั่วโมง): รู้ช้า และแก้เสร็จแล้วยังดังต่ออีกเป็นชั่วโมง

ทางออกจาก [SRE Workbook](https://sre.google/workbook/alerting-on-slos/) คือเตือนตาม burn rate และดู**สองช่วงพร้อมกัน**

| ช่วงยาว | ช่วงสั้น | Burn rate | ใช้งบไปแล้ว | ทำอะไร |
|---|---|---|---|---|
| 1 ชั่วโมง | 5 นาที | 14.4 | 2% | ปลุกคน |
| 6 ชั่วโมง | 30 นาที | 6 | 5% | ปลุกคน |
| 3 วัน | 6 ชั่วโมง | 1 | 10% | เปิด ticket |

ช่วงยาวยืนยันว่า**หนักพอ** ช่วงสั้นยืนยันว่า**ยังเกิดอยู่** 14.4 มาจาก 2% × 720 ชั่วโมง ÷ 1 ชั่วโมง

จาก [`slo.yml`](../../labs/observability/prometheus/rules/slo.yml)

```yaml
- alert: LinksErrorBudgetFast
  expr: |
    (slo:errors:ratio_rate1h > 14.4 * 0.001 and slo:errors:ratio_rate5m > 14.4 * 0.001)
    or
    (slo:errors:ratio_rate6h > 6 * 0.001 and slo:errors:ratio_rate30m > 6 * 0.001)
  labels: { severity: page, service: links }
  annotations:
    summary: 'ผู้ใช้ได้ error {{ $value | humanizePercentage }} งบ 30 วันกำลังหมดเร็ว'
    runbook: labs/observability/runbooks/error-budget.md
```

## 3. มันเร็วแค่ไหน

เราป้อนข้อมูลสมมติให้กฎชุดนี้ด้วย `promtool` ปกติมา 3 วันแล้วเริ่มพัง กฎถูกคำนวณทุก 1 นาที

| error | ดังหลังจาก |
|---|---|
| 100% | 2 นาที |
| 10% | 9 นาที |
| 5% | 19 นาที |
| 2% | 44 นาที |
| 1% | 3 ชั่วโมง 37 นาที |
| 0.5% | ไม่ปลุก (เป็นเรื่องของ ticket) |

พังหนักรู้เร็ว พังเบารู้ช้า ตามสัดส่วนความเสียหาย และกรณี error 10% นาน 20 นาที alert ดับเองราว 4 นาทีหลังปัญหาจบ

> **ใน lab จะดังเร็วกว่านี้มาก** เราได้ข้อความใน **15 วินาที**ที่ error 5% เพราะ Prometheus เพิ่งมีข้อมูลไม่กี่นาที ช่วง "1 ชั่วโมง" กับ "3 วัน" จึงคำนวณจากไม่กี่นาทีนั้นเหมือนกันหมด alert ของ ticket ก็ดังพร้อมกัน ระบบที่เพิ่งติดตั้งในงานจริงเป็นแบบนี้ในวันแรก ๆ

## 4. ทดสอบ alert เหมือนทดสอบโค้ด

alert ที่เขียนผิดไม่มี error มันแค่เงียบ คุณจะรู้ในวันที่ต้องการมันที่สุด

[`slo_test.yml`](../../labs/observability/prometheus/tests/slo_test.yml)

```yaml
- name: สะดุดนาทีเดียวแล้วหาย ไม่ปลุกใคร
  input_series:
    - { series: 'http_requests_total{service="links",code="200"}', values: "0+100x360 36050+100x60" }
    - { series: 'http_requests_total{service="links",code="500"}', values: "0+0x360 50+0x60" }
  alert_rule_test:
    - { eval_time: 362m, alertname: LinksErrorBudgetFast, exp_alerts: [] }
```

`0+100x360` คือเริ่มที่ 0 บวก 100 ไปอีก 360 ครั้ง หนึ่งครั้งต่อนาที

```bash
./check.sh
```

```console
  SUCCESS: 8 rules found
Processing test file: prometheus/tests/slo_test.yml
  SUCCESS
✓ ผ่านทั้งหมด
```

ใส่ใน CI ของ repo ที่เก็บกฎ กรณีที่ควรมีเสมอ: พังจริงต้องดัง, สะดุดต้องไม่ดัง และ**ไม่มีข้อมูลเลยต้องไม่เงียบ**

## 5. กรณีที่เราพลาดเอง: ล่มทั้งตัวแล้วไม่มีใครรู้

ชุดแรกของ lab มีแค่ alert จาก metric ของแอป แล้วเราลองโจทย์ข้อ 7 ที่แอปรับงานไม่ทันจนตอบใครไม่ได้เลย

- ผู้ใช้พัง 100%
- `/metrics` ก็ตอบไม่ทัน metric จึง**หายไป**
- `LinksErrorBudgetFast` คำนวณจาก metric ที่ไม่มี จึง**เงียบ**
- 2 นาทีผ่านไป มีแค่ ticket ว่าดึง metric ไม่ได้ ไม่มีใครถูกปลุก

ยิ่งพังหนัก alert ยิ่งเงียบ เราแก้สองชั้น

```yaml
- alert: UsersFailing                    # วัดจากฝั่งผู้ใช้ ไม่พึ่งแอป
  expr: sum(rate(user_requests_total{result="bad"}[2m])) / sum(rate(user_requests_total[2m])) > 0.1
  for: 1m
- alert: LinksMetricsMissing             # ไม่มีข้อมูล ≠ ไม่มีปัญหา
  expr: absent(up{service="links"} == 1)
  for: 1m
```

ทำใหม่สามรอบ ได้ข้อความใน **70, 85 และ 93 วินาที**

```console
07:13:01 [page] FIRING   UsersFailing: วัดจากฝั่งผู้ใช้: ล้มเหลว 65.59%
```

ในงานจริง ฝั่งผู้ใช้คือ metric ของ load balancer หรือโปรแกรมที่เรียกเว็บจากภายนอก **ขออย่างน้อยหนึ่งตัวที่ไม่พึ่งแอปที่มันเฝ้า**

## 6. Alertmanager: ส่งให้ถูกคน

Prometheus ตัดสินว่าอะไรผิดปกติ Alertmanager ตัดสินว่าจะบอกใครอย่างไร

```mermaid
flowchart LR
  P[Prometheus] -->|alert| G["group<br/>รวมเรื่องเดียวกัน"] --> I["inhibit<br/>ตัดเรื่องซ้ำ"] --> S["silence<br/>ปิดชั่วคราว"] --> R{severity}
  R -->|page| M[โทรศัพท์]
  R -->|ticket| T[รายการงาน]
```

| ความสามารถ | แก้ปัญหา |
|---|---|
| **Group** | Pod 50 ตัวพังพร้อมกัน ได้ข้อความเดียว ไม่ใช่ 50 |
| **Inhibit** | มี page ของ `links` แล้ว ไม่ต้องส่ง ticket ของ `links` ซ้ำ |
| **Silence** | ปิดชั่วคราวระหว่างซ่อมตามแผน |
| `repeat_interval` | ยังไม่หายใน 4 ชั่วโมง เตือนซ้ำ |

ตรวจว่า alert จะไปหาใครโดยไม่ต้องส่งจริง

```bash
docker compose exec alertmanager amtool config routes test \
  --config.file=/etc/alertmanager/alertmanager.yml severity=page service=links
```

```console
page
```

**Silence คือกับดัก** ใส่ให้สั้นที่สุด มีชื่อและเหตุผล

```bash
docker compose exec alertmanager amtool --alertmanager.url=http://localhost:9093 \
  silence add --author=me --comment="อัปเกรด Redis" --duration=30m alertname=LinksSlow service=links
```

ระบุ `alertname` ด้วย อย่าใช้แค่ `service=links` เพราะจะปิดทุกอย่างของ service นั้น รวมถึงตอนมันล่มจริง โจทย์ข้อ 8 คือเรื่องนี้

ใน lab ปลายทางเป็น webhook ของจริงเปลี่ยนที่ `receivers` เป็น PagerDuty, Slack, อีเมล ฯลฯ เรายังไม่ได้ลองส่งถึงบริการเหล่านั้น

## 7. Runbook

ทุก alert มีลิงก์ไปหน้าที่บอกว่าทำอะไร เขียนให้คนที่เพิ่งตื่นตีสามและไม่เคยแตะระบบนี้ทำตามได้

ดู [`error-budget.md`](../../labs/observability/runbooks/error-budget.md) มีสี่อย่าง: **หมายความว่าอะไร · ผู้ใช้เจออะไร · 5 นาทีแรกทำอะไร · ตามใครต่อ** `check.sh` ตรวจให้ว่าทุก alert มี runbook และไฟล์มีอยู่จริง

ถ้าเขียน runbook ไม่ได้ แปลว่ายังไม่รู้ว่าจะให้คนทำอะไร ยังไม่ควรปลุก ถ้า runbook เป็นคำสั่งตายตัวทุกขั้น ให้เครื่องทำแทน

## 8. ดูแลไม่ให้ล้น

Google ตั้งเพดานไว้ที่[ไม่เกินสองเหตุการณ์ต่อกะ 12 ชั่วโมง](https://sre.google/sre-book/being-on-call/) เพราะแต่ละเรื่องต้องมีเวลาแก้และเขียนสรุป

ทุกสัปดาห์เปิดรายการ alert ที่ดัง ถามทีละอัน

| คำตอบ | ทำ |
|---|---|
| ไม่ต้องทำอะไร | ลบ หรือลดเป็น ticket |
| ทำเหมือนเดิมทุกครั้ง | ทำให้อัตโนมัติ |
| ดังช้าไป ผู้ใช้บอกก่อน | เพิ่มหรือปรับ |

ใน lab ก็มีตัวอย่าง `AppRestarting` ส่ง ticket เมื่อแอปเปิดใหม่ 3 ครั้งใน 10 นาที แล้วมันดังเพราะเราเปลี่ยนเวอร์ชันถี่เอง ไม่ใช่แอปพัง ทีมที่ deploy บ่อยต้องแยกสองเรื่องนี้ออกจากกัน ไม่อย่างนั้นจะเป็น alert ตัวแรกที่ไม่มีใครอ่าน

## แบบฝึก

1. จับเวลาเอง: `./fault.sh fresh` รอ 1 นาที `./fault.sh 2` แล้วดู `pager` ว่าได้ข้อความเมื่อไร จากนั้น `reset` แล้วดูว่า `RESOLVED` มาเมื่อไร
2. เพิ่ม unit test: error 100% นาน 2 นาที ต้องดังไหม รัน `./check.sh`
3. เขียน alert "Redis ใช้ memory เกิน 80% ของเพดาน" พร้อมระดับและ runbook ให้เหตุผลว่าทำไมเป็นระดับนั้น
4. ตอนกลางคืนระบบมี request นาทีละ 2 ครั้ง พลาดหนึ่งครั้งเกิดอะไรกับ alert เสนอทางแก้สองทาง

<details><summary>แนวตอบ</summary>

1. ข้อความแรกไม่ถึงนาที ส่วน RESOLVED ช้ากว่า เพราะต้องรอให้ช่วงสั้นหลุดจากเกณฑ์ และช่วง 30 นาทีก็ยังมี error ค้างอยู่
2. ดัง ตามตารางที่ 2 นาที
3. ticket เพราะยังไม่มีผู้ใช้เดือดร้อน และมีเวลาแก้ ต้องกันกรณี `maxmemory` เป็น 0 ซึ่งแปลว่าไม่จำกัด
4. พลาดครั้งเดียวคือ 50% ของนาทีนั้น ปลุกทันที ทางแก้: เพิ่มเงื่อนไขจำนวนขั้นต่ำ, ส่ง request จำลองเพิ่ม หรือรวมหลาย service เล็กเข้าด้วยกัน
</details>

## เช็กความเข้าใจ

1. ทำไมต้องสองช่วงเวลา ช่วงเดียวเสียอะไร
2. "CPU เกิน 90% นาน 5 นาที" ควรปลุกคนไหม
3. alert เงียบมาทั้งเดือน แน่ใจได้อย่างไรว่ายังทำงาน

<details><summary>เฉลย</summary>

1. ยาวอย่างเดียวดังค้างหลังแก้แล้ว สั้นอย่างเดียวดังเพราะสะดุดเล็กน้อย
2. ไม่ ถ้าผู้ใช้ไม่ช้าและไม่พัง อาจแปลว่าใช้เครื่องคุ้ม
3. unit test ใน CI, ซ้อมทำให้พัง และ alert ที่ดังตลอดเวลาโดยมีปลายทางโวยเมื่อไม่ได้รับ (ตอน 10.10)
</details>

## อ่านต่อ

- [Alerting on SLOs](https://sre.google/workbook/alerting-on-slos/) · [Prometheus: Alerting](https://prometheus.io/docs/practices/alerting/) · [Unit testing rules](https://prometheus.io/docs/prometheus/latest/configuration/unit_testing_rules/)
- [Alertmanager](https://prometheus.io/docs/alerting/latest/alertmanager/)

[← 10.7](7-slo.md) · [↑ บทที่ 10](../10-observability-sre.md) · [ถัดไป: 10.9 บน Kubernetes →](9-kubernetes.md)
