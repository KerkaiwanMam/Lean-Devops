# 9.8 Blue-green และ canary ด้วย Argo Rollouts

**จบตอนนี้ทำได้:** ปล่อยเวอร์ชันที่มีบั๊กแล้วระบบถอยเองภายในครึ่งนาที และเลือกวิธีปล่อยได้พร้อมเหตุผล

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [9.4](4-rollback.md), [8.4 rolling update](../k8s/4-release.md)

## 1. สิ่งที่ rolling update จับไม่ได้

readiness probe กันเวอร์ชันที่**เปิดไม่ขึ้น** แต่บั๊กจริงส่วนใหญ่เปิดขึ้นสวยงาม `demo:flaky` ของเราตอบ `/healthz` ถูกเสมอ แต่ตอบ 500 ราว 30% ของ request จริง

Kubernetes เห็นว่า Ready, Argo CD เห็นว่า `Synced` และ `Healthy` ส่วนผู้ใช้เจอ error สามในสิบครั้ง ต้องมีใครดู**ผลของ request** แล้วตัดสิน

| วิธี | ทำอย่างไร | ผู้ใช้ที่เจอบั๊ก | ทรัพยากร | ต้องมี |
|---|---|---|---|---|
| Rolling update | เปลี่ยนทีละ Pod | ทุกคน (ถ้า probe ผ่าน) | +1 Pod | – |
| **Blue-green** | เปิดครบชุดข้าง ๆ ตรวจ แล้วสลับ | ไม่มีก่อนสลับ ทุกคนหลังสลับ | 2 เท่า | คนหรือ test ที่ตรวจ |
| **Canary** | ให้ส่วนน้อยลองก่อน | ส่วนน้อย | +เล็กน้อย | metric ที่ดี และ traffic มากพอ |
| Feature flag | deploy แล้วแต่ปิดไว้ | เลือกได้ | – | โค้ดรองรับ และวินัยในการลบ flag |

[Argo Rollouts](https://argo-rollouts.readthedocs.io/) ให้ `Rollout` ซึ่งเขียนเหมือน Deployment เกือบทุกบรรทัด ต่างที่ `strategy`

```bash
./addons.sh rollouts      # Argo Rollouts กับ Prometheus ขนาดเล็ก
cp -R rollouts/canary rollouts/bluegreen work/config/
git -C work/config add . && git -C work/config commit -m "canary, bluegreen" && git -C work/config push
for n in canary bluegreen; do sed "s/NAME/$n/g" rollouts/app.yaml | kubectl apply -f -; done
```

## 2. Canary

[`canary/web.yaml`](../../labs/gitops/rollouts/canary/web.yaml)

```yaml
kind: Rollout
spec:
  replicas: 5
  strategy:
    canary:
      maxSurge: 1
      maxUnavailable: 0
      steps:
        - setWeight: 20                 # 1 ใน 5 ตัว
        - analysis:                     # ตัวเลขตัดสิน
            templates: [{ templateName: success-rate }]
            args:
              - name: hash
                valueFrom: { podTemplateHashValue: Latest }
        - setWeight: 60
        - pause: { duration: 10s }
```

แล้วบอกว่า "ดี" คืออะไร (query ตัดให้สั้น ไฟล์จริงนับเฉพาะ `/version` ไม่นับ health check)

```yaml
kind: AnalysisTemplate
spec:
  metrics:
    - name: success-rate
      initialDelay: 20s                 # รอให้มีข้อมูลก่อน
      interval: 5s
      count: 5
      failureLimit: 1                   # ตกเกิน 1 ครั้ง = ถอย
      successCondition: len(result) > 0 && result[0] >= 0.95
      provider:
        prometheus:
          query: |
            sum(rate(http_requests_total{hash="{{args.hash}}", code!~"5.."}[20s]))
            / sum(rate(http_requests_total{hash="{{args.hash}}"}[20s]))
```

`hash` คือป้ายที่ Rollouts ติดให้ Pod แต่ละเวอร์ชัน **ต้องวัดเฉพาะตัวใหม่** ถ้าวัดรวม ตัวใหม่ 1 ใน 5 ที่พัง 30% จะเหลือแค่ 6% ในค่ารวม ซึ่งแทบมองไม่เห็น

### ปล่อยเวอร์ชันที่ดี

แก้ `newTag` ใน `canary/kustomization.yaml` แล้ว push

```console
+4s   Progressing - more replicas need to be updated
+50s  Paused - CanaryPauseStep
+59s  Progressing
+64s  Healthy

    690 1
   1349 2
```

64 วินาที ผู้ใช้จำลองเรียก 2,039 ครั้ง ไม่พลาดเลย ช้ากว่า rolling update เพราะเวลาส่วนใหญ่ใช้ไปกับการดูตัวเลข นั่นคือสิ่งที่เราจ่าย

### ปล่อยเวอร์ชันที่มีบั๊ก

ตั้ง `newTag: "flaky"`

```console
+1s   Progressing - more replicas need to be updated
+27s  Degraded

Status:   ✖ Degraded
Message:  RolloutAborted: ... Metric "success-rate" assessed Failed due to failed (2) > failureLimit (1)
Images:   demo:2 (stable)
```

| | ผู้ใช้ที่เจอ error |
|---|---|
| canary | 52 จาก 979 ครั้ง (**5.3%**) เป็นเวลา 27 วินาที แล้วหยุด |
| rolling update | ราว 30% จนกว่าจะมีคนรู้ตัวและ revert |

ไม่มีใครกดอะไร ค่าที่วัดได้คือ 0.69 และ 0.68 จากเกณฑ์ 0.95

### ถอยแล้ว แต่ Git ยังไม่ถอย

```console
Sync Status:    Synced
Health Status:  Degraded
```

Git ยังสั่ง `flaky` อยู่ Rollouts แค่ไม่ยอมไปต่อ และจะไม่ลองเวอร์ชันเดิมซ้ำเอง **ต้อง `git revert`** ให้ Git ตรงกับความจริง แอปจึงกลับเป็น `Healthy` ถ้าทิ้งไว้ คนถัดไปที่เปิดดูจะคิดว่า flaky รันอยู่

## 3. สิ่งที่ทำให้ canary ใช้ไม่ได้ผล

**ไม่มีคนใช้ตอนปล่อย** ระบบที่มี request นาทีละสองครั้ง ตัวเลขไม่มีความหมาย `len(result) > 0` ของเราทำให้ "ไม่มีข้อมูล" นับเป็นไม่ผ่าน ถ้าไม่เขียนไว้ การวัดจะ error เพราะไม่มีสมาชิกตัวแรกให้อ่าน

**วัดเร็วเกินไป** `rate[20s]` ต้องมีข้อมูลสองจุดขึ้นไป จึงต้องมี `initialDelay`

**วัดแต่ error** เวอร์ชันที่ช้าลง 10 เท่าแต่ตอบ 200 จะผ่าน เพิ่ม metric ของ latency เป็นอย่างน้อย

**แบ่งตามจำนวน Pod** วิธีของเรา 20% = 1 ใน 5 Pod จะให้ 1% ต้องมี 100 Pod ถ้าต้องการละเอียดกว่านั้นใช้ [traffic routing](https://argo-rollouts.readthedocs.io/en/stable/features/traffic-management/) ผ่าน Gateway API หรือ service mesh ซึ่ง lab นี้ยังไม่ได้ทดสอบ

**คนเดียวกันเจอสองเวอร์ชันสลับกัน** ถ้าหน้าเว็บกับ API ต้องเป็นรุ่นเดียวกัน ต้องมี sticky session หรือใช้ blue-green

**worker ที่อ่านจาก queue** ไม่มี traffic ให้แบ่ง ตัวใหม่จะหยิบงานจริงทันที

> **จากการทดลองของเรา:** รอบแรกเวอร์ชันดีก็มี error 16 ครั้ง เป็น `Connection refused` จาก Pod เก่าที่ปิดก่อน traffic หยุดมา ไม่ใช่จาก canary เพิ่ม `preStop: sleep 5` แบบ[ตอน 8.4](../k8s/4-release.md) แล้วเหลือ 0 **เครื่องมือปล่อยเวอร์ชันไม่ได้แทนพื้นฐานที่ขาด**

## 4. Blue-green

```yaml
  strategy:
    blueGreen:
      activeService: web              # ผู้ใช้
      previewService: web-preview     # ทีมเรา
      autoPromotionEnabled: false     # รอคนกด
      scaleDownDelaySeconds: 60       # ชุดเก่าอยู่ต่ออีก 60 วินาที
```

push `demo:2`

```console
Status:   ॥ Paused
Message:  BlueGreenPause
Images:   demo:1 (stable, active)
          demo:2 (preview)
Current:  4                            ← สองชุด

web:          {"version":"1"}
web-preview:  {"version":"2"}
```

ผู้ใช้ยังได้เวอร์ชัน 1 ทีมลองเวอร์ชัน 2 ด้วยระบบจริง database จริง Argo CD ขึ้น `Suspended` ซึ่งแปลว่ารอคน ไม่ใช่เสีย พอใจแล้วสลับ

```bash
kubectl argo rollouts promote web -n bluegreen
```

ทุก request ไปเวอร์ชัน 2 ในคราวเดียว

### ย้อนเร็ว แต่ไม่ถาวร

```console
$ kubectl argo rollouts undo web -n bluegreen
web:          {"version":"1"}
web-preview:  {"version":"2"}
```

ผู้ใช้กลับไปเวอร์ชัน 1 ในไม่กี่วินาที แต่ดูบรรทัดที่สอง: `selfHeal` เห็นว่า Git ยังสั่ง 2 จึงเอา 2 กลับมาเป็น preview รอให้ใครสักคนกด promote อีกรอบโดยไม่รู้เรื่อง **`undo` ใช้ห้ามเลือด แล้ว `git revert` ตามทันที**

ถ้าเปิด `autoPromotionEnabled: true` ไว้ ตัวที่เสียจะกลับขึ้นไปเอง ข้อนี้เป็นเหตุผลให้เก็บด่านคนกดไว้เมื่อใช้คู่กับ `selfHeal`

### database ยังเป็นก้อนเดียว

ทั้งสองวิธีมีสองเวอร์ชันพร้อมกันบน database เดียว นานกว่า rolling update ด้วยซ้ำ expand/contract จาก[ตอน 9.5](5-database.md) จึงยิ่งจำเป็น

## 5. deploy กับ release คนละเรื่อง

- **deploy** โค้ดไปอยู่บนเครื่อง production
- **release** ผู้ใช้เห็นของใหม่

Feature flag แยกสองอย่างนี้ออกจากกันสนิท โค้ดขึ้นไปวันจันทร์โดยปิดไว้ เปิดให้ 1% วันพุธ ถ้าพังก็ปิดโดยไม่ต้อง deploy แลกกับเงื่อนไขในโค้ดที่ต้องกลับมาลบ ตั้งวันหมดอายุให้ flag ทุกตัวตั้งแต่วันที่สร้าง

## 6. เลือกอย่างไร

1. เริ่มจาก **rolling update ที่ทำถูก** (probe, preStop, PDB) พอสำหรับแอปส่วนใหญ่
2. ต้องลองบน production ก่อนเปิด หรือสองเวอร์ชันปนกันไม่ได้ → **blue-green** ซึ่ง[เอกสารของ Rollouts](https://argo-rollouts.readthedocs.io/en/stable/concepts/) ก็แนะนำให้เริ่มจากตัวนี้
3. คนใช้เยอะ มี metric ที่เชื่อได้ → **canary**
4. อยากเปิดเฉพาะลูกค้าบางกลุ่ม → **feature flag**

ไม่ต้องใช้กับทุกแอป Rollouts คือ controller อีกตัวที่ต้องดูแล

## แบบฝึก

1. ปล่อย `flaky` แบบ canary แล้ว `git revert` จับเวลาทั้งหมด เทียบกับปล่อยด้วย `shop-dev` แบบ rolling update
2. เปลี่ยนเกณฑ์เป็น 0.60 แล้วปล่อย `flaky` อีกครั้ง เกิดอะไรขึ้น บทเรียนคืออะไร
3. ลบ Deployment `users` ออก (ไม่มีคนใช้) แล้วปล่อยเวอร์ชันดี
4. เพิ่ม `prePromotionAnalysis` ให้ blue-green เพื่อตรวจก่อนให้คนกด

<details><summary>แนวตอบ</summary>

1. canary หยุดเองใน 27–28 วินาที แบบ rolling ขึ้นกับว่าคุณรู้ตัวเมื่อไร
2. ผ่านขึ้นไปครบ 100% canary ดีเท่ากับเกณฑ์ที่ตั้ง เกณฑ์ควรมาจากค่าปกติของระบบ
3. ถอย เพราะไม่มีข้อมูลนับเป็นไม่ผ่าน ปลอดภัยแต่ deploy ตอนไม่มีคนใช้ไม่ได้
4. ใช้ AnalysisTemplate แบบ Job ที่ยิง `web-preview` ได้ ไม่ต้องรอ traffic
</details>

## เช็กความเข้าใจ

1. ทำไมต้องวัดแยกเฉพาะ Pod เวอร์ชันใหม่
2. canary ถอยแล้ว ทำไมยังต้อง revert ใน Git
3. blue-green ย้อนเร็วเพราะอะไร และเร็วแบบนั้นได้นานเท่าไรในตัวอย่างนี้
4. แอปที่มีผู้ใช้วันละ 50 คนควรใช้ canary ไหม

<details><summary>เฉลย</summary>

1. ค่ารวมถูกกลบด้วยเวอร์ชันเก่าที่ปกติ
2. Git ยังสั่งเวอร์ชันที่เสีย สถานะค้างเป็น Degraded และคนอื่นอ่าน Git แล้วเข้าใจผิด
3. ชุดเก่ายังรันอยู่ แค่สลับ Service ได้ 60 วินาทีตาม `scaleDownDelaySeconds` หลังจากนั้นต้องเปิดใหม่
4. ไม่ ข้อมูลไม่พอให้ตัดสิน ใช้ rolling update หรือ blue-green
</details>

## อ่านต่อ

- [Argo Rollouts: Canary](https://argo-rollouts.readthedocs.io/en/stable/features/canary/) · [BlueGreen](https://argo-rollouts.readthedocs.io/en/stable/features/bluegreen/) · [Analysis](https://argo-rollouts.readthedocs.io/en/stable/features/analysis/)
- [Google SRE Workbook: Canarying Releases](https://sre.google/workbook/canarying-releases/)
- [Martin Fowler: Feature Toggles](https://martinfowler.com/articles/feature-toggles.html)

[← 9.7](7-secrets.md) · [↑ บทที่ 9](../09-gitops.md) · [ถัดไป: 9.9 ไล่ปัญหา →](9-debug.md)
