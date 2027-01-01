# 8.2 Pod, Deployment และการเปลี่ยนเวอร์ชัน

**จบตอนนี้ทำได้:** เขียน Deployment เอง เปลี่ยนเวอร์ชัน รู้ว่าระหว่างนั้นเกิดอะไร จับได้เมื่อเวอร์ชันใหม่เสีย และย้อนกลับ

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [8.1](1-start.md)

## 1. Pod คืออะไร ทำไมไม่ใช่แค่ container

**Pod** คือหน่วยเล็กสุดที่ Kubernetes เปิดได้ ข้างในมี container หนึ่งตัวหรือมากกว่าที่ **อยู่เครื่องเดียวกันเสมอ ใช้ IP เดียวกัน และแชร์ไฟล์กันได้** ส่วนใหญ่มีแค่ตัวเดียว

เปรียบเหมือนห้องในหอพัก ปกติมีคนเดียว บางห้องมีผู้ช่วยอยู่ด้วย คนในห้องเดียวกันคุยกันผ่าน `localhost`

Pod มีนิสัยสำคัญสามข้อ

1. **ตายแล้วไม่ฟื้น** ตัวใหม่ที่มาแทนคือคนละ Pod ชื่อใหม่ IP ใหม่ จึงห้ามจำ IP ของ Pod
2. **ไม่ย้ายเครื่อง** ถ้าเครื่องพัง ตัวเก่าถูกทิ้ง แล้วมีตัวใหม่เกิดที่อื่น
3. **container ใน Pod เปิดใหม่ได้** ถ้าโปรแกรมตาย kubelet เปิด container ใหม่ใน Pod เดิม เลข `RESTARTS` จึงเพิ่มแต่ชื่อไม่เปลี่ยน

แยกข้อ 1 กับ 3 ให้ออก: **RESTARTS เพิ่ม = โปรแกรมตาย ชื่อเปลี่ยน = Pod ถูกแทนที่** สองอย่างนี้มีสาเหตุคนละชุด

### ตัวช่วยใน Pod: init และ sidecar

| | ทำเมื่อไร | ตัวอย่าง |
|---|---|---|
| **init container** | ก่อนแอปเริ่ม ต้องจบก่อนแอปถึงเปิด | เตรียมไฟล์, รอ database, migration |
| **sidecar** | คู่กับแอปตลอด | ส่ง log, proxy |

sidecar คือ init container ที่ใส่ `restartPolicy: Always` ([เอกสาร](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/)) ตัวอย่างอยู่ใน [`init-sidecar.yaml`](../../labs/k8s/examples/init-sidecar.yaml)

```console
$ kubectl get pod helpers
NAME      READY   STATUS     RESTARTS   AGE
helpers   0/2     Init:0/2   0          0s
helpers   2/2     Running    0          1s

$ kubectl logs helpers -c prepare
เตรียมไฟล์
$ kubectl logs helpers -c log-tail
เปิดแล้ว
```

`READY 2/2` นับแอปกับ sidecar ส่วน init ที่จบไปแล้วไม่นับ เมื่อ Pod มีหลาย container ต้องระบุ `-c` ตอนดู log

## 2. Deployment, ReplicaSet, Pod

แทบไม่มีใครสร้าง Pod ตรง ๆ เพราะตายแล้วจบ เราสร้าง **Deployment** แล้วมันดูแลต่อเป็นชั้น

```mermaid
flowchart TD
  D[Deployment demo<br/>ดูแลเวอร์ชัน] --> R1[ReplicaSet 785cfb988c<br/>image demo:1 · 0 ตัว]
  D --> R2[ReplicaSet 85bd596648<br/>image demo:2 · 3 ตัว]
  R2 --> P1[Pod]
  R2 --> P2[Pod]
  R2 --> P3[Pod]
```

- **ReplicaSet** รักษาจำนวน Pod ของ *แบบเดียว*
- **Deployment** มีหลาย ReplicaSet ตัวละเวอร์ชัน เปลี่ยนเวอร์ชันคือค่อย ๆ ย้ายจำนวนจากตัวเก่าไปตัวใหม่

ชื่อ Pod `demo-85bd596648-7g2vs` จึงอ่านได้: Deployment – ReplicaSet – สุ่ม ตัวกลางมาจากการคำนวณเนื้อหาใน `template` **แก้อะไรใน `template` ก็ตาม ได้ ReplicaSet ใหม่และ Pod ถูกแทนที่ทั้งหมด** แต่แก้ `replicas` ไม่เกิด

### Label คือกาวที่ยึดทุกอย่าง

ReplicaSet หา Pod ของตัวเองด้วย **label** ไม่ใช่รายชื่อ Service ก็ใช้วิธีเดียวกัน label ไม่ตรงหนึ่งตัวอักษร ของจึงไม่เจอกันโดยไม่มี error ใด ๆ เป็นสาเหตุของโจทย์ซ่อมข้อหนึ่งในตอน 8.10

```bash
kubectl get pods --show-labels
kubectl get pods -l app=demo
```

`selector` ของ Deployment แก้ไม่ได้หลังสร้าง ตั้งให้ดีแต่แรก และอย่าใส่เลขเวอร์ชัน

## 3. เปลี่ยนเวอร์ชัน

ปกติแก้ `image` ในไฟล์แล้ว `apply` ในตัวอย่างใช้คำสั่งตรงเพื่อให้เห็นเร็ว

```console
$ kubectl set image deployment/demo demo=demo:2
$ kubectl get replicaset -l app=demo
NAME              DESIRED   CURRENT   READY
demo-785cfb988c   3         3         3      ← เก่า ยังครบ
demo-85bd596648   1         1         0      ← ใหม่ กำลังเปิด

$ kubectl rollout status deployment/demo
deployment "demo" successfully rolled out
```

เปิดตัวใหม่ก่อน พร้อมแล้วจึงปิดตัวเก่าหนึ่งตัว วนจนครบ เรียกว่า **rolling update** คุมด้วยสองค่า

```yaml
spec:
  strategy:
    rollingUpdate:
      maxSurge: 1         # เกินจำนวนได้กี่ตัว
      maxUnavailable: 0   # ขาดได้กี่ตัว
```

| ตั้งค่า | ผล | ใช้เมื่อ |
|---|---|---|
| `1` / `0` | ไม่เคยต่ำกว่าจำนวนที่ตั้ง แต่ช้ากว่า | แอปที่ผู้ใช้เรียก |
| `25%` / `25%` | ค่าเริ่มต้น เร็วกว่า กำลังลดชั่วคราว | มีหลาย Pod |
| `strategy.type: Recreate` | ปิดหมดแล้วค่อยเปิด **มีช่วงใช้ไม่ได้** | สองเวอร์ชันอยู่พร้อมกันไม่ได้ |

ระหว่างทางมีสองเวอร์ชันรับงานพร้อมกันเสมอ **โค้ดใหม่กับเก่าต้องใช้ database เดียวกันได้** การลบ column พร้อมกับปล่อยโค้ดใหม่จะทำให้ตัวเก่าพังกลางทาง ต้องแยกเป็นหลายรอบ

ค่าเริ่มต้นไม่ได้แปลว่าผู้ใช้ไม่เห็น error เราวัดแล้วในตอน 8.4 ผู้ใช้พลาดไป 184 ครั้ง

## 4. เวอร์ชันใหม่เสีย

ลองใส่ tag ที่ไม่มีจริง

```console
$ kubectl set image deployment/demo demo=demo:9
$ kubectl get pods
NAME                    READY   STATUS         RESTARTS   AGE
demo-7686b8b699-gxncq   0/1     ErrImagePull   0          6s
demo-85bd596648-7g2vs   1/1     Running        0          12s
demo-85bd596648-kq4zp   1/1     Running        0          15s
demo-85bd596648-vfpln   1/1     Running        0          9s

$ kubectl get deployment demo
NAME   READY   UP-TO-DATE   AVAILABLE   AGE
demo   3/3     1            3           3m3s
```

ยิง request ระหว่างนี้ 2,551 ครั้ง สำเร็จทั้งหมดและได้เวอร์ชัน 2 ทุกครั้ง **ตัวใหม่ไม่พร้อม ตัวเก่าจึงไม่ถูกปิด** ของเสียหยุดอยู่แค่ตัวเดียว

แต่ดู `READY 3/3` อีกครั้ง มันดูปกติทั้งที่ deploy ค้าง ต้องดู `UP-TO-DATE 1` ถึงจะรู้ คนที่ดูแค่ `READY` จะเชื่อว่าเวอร์ชันใหม่ขึ้นแล้ว

### ให้ pipeline รู้ตัว

`kubectl apply` จบทันทีโดยไม่รอ **pipeline ที่มีแค่ `apply` จึงเขียวเสมอแม้ deploy ล้ม** ต้องตามด้วย `rollout status` และกำหนดเวลา

```yaml
spec:
  progressDeadlineSeconds: 60   # ค่าเริ่มต้น 600
```

```console
$ kubectl rollout status deployment/demo
Waiting for deployment "demo" rollout to finish: 1 out of 3 new replicas have been updated...
error: deployment "demo" exceeded its progress deadline
$ echo $?
1
```

Kubernetes รายงานว่าล้ม แต่ **ไม่ย้อนกลับให้เอง** ต้องมีคนหรือ pipeline สั่ง

## 5. ย้อนกลับ

```console
$ kubectl rollout undo deployment/demo
Warning: resource deployments/demo was previously managed with 'kubectl apply'. Rolling back will not
update the kubectl.kubernetes.io/last-applied-configuration annotation ...
deployment.apps/demo rolled back
```

ทำงานได้เพราะ ReplicaSet เก่ายังอยู่ (เก็บ 10 ตัว ตั้งด้วย `revisionHistoryLimit`) ระบบแค่ย้ายจำนวนกลับ

คำเตือนสำคัญกว่าที่เห็น มันบอกว่า **ไฟล์ใน Git ยังเป็นเวอร์ชันเสียอยู่** ใคร `apply` ครั้งต่อไปของเสียจะกลับมา ขั้นตอนที่ถูกคือ `undo` เพื่อหยุดเลือด แล้ว revert commit ใน Git ทันที

ดูประวัติได้ แต่คอลัมน์เหตุผลว่างถ้าไม่จดเอง

```console
$ kubectl rollout history deployment/demo
REVISION  CHANGE-CAUSE
4         <none>
7         demo:1
8         demo:2
```

ค่าที่มีมาจาก annotation `kubernetes.io/change-cause` ในทีมจริงให้ดูประวัติจาก Git แทน

## 6. คำสั่งที่ใช้บ่อย

```bash
kubectl rollout restart deployment/demo   # เปิดใหม่ทุกตัวแบบทยอย โดยไม่เปลี่ยนเวอร์ชัน
kubectl rollout pause deployment/demo     # หยุดกลางทาง
kubectl rollout resume deployment/demo
kubectl scale deployment demo --replicas=5
```

## 7. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ทุกผลลัพธ์รันจริงบน kind รวมการยิง request ระหว่าง deploy ที่เสีย ส่วน `Recreate`, `pause` และ `resume` เขียนตามเอกสาร

## แบบฝึก

1. เปลี่ยนเป็น `demo:2` โดยแก้ไฟล์ แล้วดู ReplicaSet สองตัวระหว่างทาง
2. ตั้ง `maxSurge: 0`, `maxUnavailable: 1` ดูว่าลำดับเปลี่ยนอย่างไร
3. เขียน Pod ที่มี init container รอจนชื่อ `redis` หาเจอก่อนเปิดแอป
4. เขียนคำสั่งสามบรรทัดสำหรับ pipeline: นำขึ้น, รอผล, ย้อนกลับถ้าล้ม
5. **ทำให้พัง:** เปลี่ยน image เป็น `demo:9` แล้ว `kubectl apply` ไฟล์เดิมที่เป็น `demo:1` เกิดอะไรขึ้น
6. **โจทย์ซ่อม:** pipeline เขียว แต่ผู้ใช้บอกว่ายังเห็นเวอร์ชันเก่า `kubectl get deployment` บอก `READY 3/3` ดูอะไรต่อ

<details><summary>แนวตอบข้อ 4 และ 6</summary>

ข้อ 4

```bash
kubectl apply -f app.yaml
kubectl rollout status deployment/demo --timeout=120s ||
  { kubectl rollout undo deployment/demo; exit 1; }
```

ข้อ 6: ดูคอลัมน์ `UP-TO-DATE` และ `kubectl get pods` จะพบ Pod ใหม่ที่ไม่พร้อม pipeline ขาด `rollout status`
</details>

## เช็กความเข้าใจ

1. ชื่อ Pod เหมือนเดิมแต่ `RESTARTS` เป็น 5 กับชื่อเปลี่ยนแต่ `RESTARTS` เป็น 0 ต่างกันอย่างไร
2. เปลี่ยน `replicas` จาก 3 เป็น 5 ได้ ReplicaSet ใหม่ไหม
3. deploy image เสีย ทำไมผู้ใช้ไม่เห็นอะไร
4. หลัง `rollout undo` ต้องทำอะไรต่อ

<details><summary>เฉลย</summary>

1. แบบแรกโปรแกรมตายซ้ำใน Pod เดิม แบบหลัง Pod ถูกแทนที่ เช่น จากการ deploy หรือเครื่องดับ
2. ไม่ เพราะ `template` ไม่เปลี่ยน
3. ตัวใหม่ไม่เคยพร้อม ตัวเก่าจึงไม่ถูกปิด
4. แก้ Git ให้ตรงกับของจริง ไม่อย่างนั้น apply ครั้งหน้าจะเอาของเสียกลับมา
</details>

## อ่านต่อ

- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [Pod lifecycle](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/)

[← 8.1](1-start.md) · [ถัดไป: 8.3 Service, DNS และ Gateway →](3-network.md)
