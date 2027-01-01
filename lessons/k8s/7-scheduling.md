# 8.7 ทรัพยากร การวาง Pod และการขยาย

**จบตอนนี้ทำได้:** ตั้ง requests กับ limits อย่างมีเหตุผล อ่าน `OOMKilled` และ `Pending` ออก ให้ระบบเพิ่ม Pod เองเมื่อโหลดขึ้น และปิดเครื่องซ่อมโดยผู้ใช้ไม่รู้สึก

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [8.4](4-release.md)

## 1. requests กับ limits

```yaml
resources:
  requests: { cpu: 50m, memory: 96Mi }   # จองไว้ ใช้เลือกเครื่อง
  limits: { memory: 192Mi }              # เพดาน ห้ามเกิน
```

- **requests** คือการจอง scheduler บวกยอดจองของทุก Pod ในเครื่อง ถ้าไม่พอก็ไม่วาง **ดูที่ยอดจอง ไม่ใช่ที่ใช้จริง**
- **limits** คือเพดานตอนทำงาน

หน่วย: CPU `1000m` = 1 core จึงแปลว่า `50m` คือ 5% ของ core ส่วน memory ใช้ `Mi`/`Gi` ระวัง `m` ตัวเล็กใน memory ซึ่งแปลว่าหนึ่งในพัน

```console
$ kubectl describe node lab-worker
Allocated resources:
  Resource           Requests   Limits
  cpu                200m (5%)  200m (5%)
  memory             50Mi (0%)  0 (0%)
```

## 2. เกินเพดานแล้วเกิดอะไร: CPU กับ memory ไม่เหมือนกัน

[`resources.yaml`](../../labs/k8s/examples/resources.yaml) มีสามตัว ตัวหนึ่งขอ memory 200 MB ทั้งที่เพดาน 100 MB

```console
NAME         READY   STATUS      RESTARTS
cpu-hog      1/1     Running     0
memory-hog   0/1     OOMKilled   2
too-big      0/1     Pending     0

$ kubectl describe pod memory-hog
    Last State:     Terminated
      Reason:       OOMKilled
      Exit Code:    137
```

**memory เกิน = ถูกฆ่า** แบ่งให้ใช้ช้าลงไม่ได้ ไม่มี log ก่อนตายเพราะ kernel ฆ่าทันที

**CPU เกิน = ถูกหน่วง** โปรแกรมไม่ตายแต่ช้า และ **ไม่มีที่ไหนบอก** `cpu-hog` ตั้งเพดาน 200m

```console
$ cat /sys/fs/cgroup/cpu/cpu.stat
nr_periods 417
nr_throttled 342
```

ถูกหยุด 342 จาก 417 ช่วง ผลต่อแอปจริง เรายิง `demo` ตัวเดียว 8 วินาที

| CPU limit | ตอบได้ |
|---|---|
| ไม่ตั้ง | 5,073 |
| `100m` | **315** และพลาด 48 |

### แล้วควรตั้งอย่างไร

| | requests | limits |
|---|---|---|
| memory | ตั้งเสมอ ใกล้ค่าที่ใช้จริงสูงสุด | **ตั้งเสมอ** กันตัวหนึ่งกินจนเครื่องล่ม |
| CPU | ตั้งเสมอ | ความเห็นต่างกัน เราไม่ตั้ง |

เหตุผลที่ไม่ตั้ง CPU limit: ตอนเครื่องว่าง แอปใช้ส่วนที่เหลือได้ ตอนแย่งกัน ระบบแบ่งตามสัดส่วน requests อยู่แล้ว ข้อแลกคือความเร็วไม่แน่นอน องค์กรที่เก็บเงินตามทีมหรือต้องการผลคงที่จะบังคับให้ตั้ง ถ้าตั้ง ต้องเฝ้าดู throttling

**หาตัวเลขจากการวัด ไม่ใช่เดา**

```console
$ kubectl top pods
NAME                    CPU(cores)   MEMORY(bytes)
demo-6f854697b7-gq9kh   1m           57Mi
redis-0                 7m           5Mi
```

`demo` ใช้ 57Mi ตอนว่าง เราจึงจอง 96 และให้เพดาน 192 ดูช่วงที่คนใช้มากที่สุดด้วย ไม่ใช่แค่ตอนว่าง (`top` ต้องมี metrics-server: `./addons.sh metrics`)

## 3. Pending: ไม่มีที่ลง

```console
$ kubectl describe pod too-big
Warning  FailedScheduling  0/3 nodes are available: 1 node(s) had untolerated taint(s), 2 Insufficient cpu.
```

อ่านแบบบวกเลข: มี 3 เครื่อง หนึ่งเครื่องไม่รับ (control plane) สองเครื่อง CPU ไม่พอจอง **ข้อความนี้บอกเหตุผลของทุกเครื่องเสมอ** ตัวเลขรวมกันต้องเท่าจำนวนเครื่อง

ทางแก้: ลดการจอง, เพิ่มเครื่อง หรือลบของที่ไม่ใช้ **เครื่องที่ CPU ว่าง 90% ก็ขึ้นว่าไม่พอได้ ถ้าถูกจองเต็ม**

## 4. บังคับว่าอยู่เครื่องไหน

| เครื่องมือ | ความหมาย | ตัวอย่าง |
|---|---|---|
| `nodeSelector` | ต้องอยู่เครื่องที่มี label นี้ | เครื่องที่มี GPU |
| affinity | แบบละเอียดกว่า บอก "อยากได้" หรือ "ต้องได้" | อยู่ใกล้ cache |
| **taint** / toleration | *เครื่อง* ปฏิเสธ Pod ที่ไม่มีบัตรผ่าน | เครื่องสงวนให้ทีม |
| `topologySpreadConstraints` | กระจายให้เท่ากัน | คนละเครื่อง คนละ zone |

```console
$ kubectl taint node lab-worker team=gpu:NoSchedule
$ kubectl run t1 --image=busybox:1.37 -- sleep 99     # ไปลง lab-worker2 เสมอ
$ kubectl taint node lab-worker team=gpu:NoSchedule-  # ขีดท้ายคือลบ
```

taint แค่ *กัน* ไม่ได้ *ดึง* Pod ที่มีบัตรผ่านยังไปเครื่องอื่นได้ จะให้อยู่เครื่องนั้นแน่ ๆ ต้องใช้คู่กับ `nodeSelector`

**กระจาย Pod เป็นสิ่งที่ควรมีเสมอ** ไม่อย่างนั้นสามตัวอาจอยู่เครื่องเดียวกัน เครื่องนั้นดับก็หายหมด

```yaml
topologySpreadConstraints:
  - maxSkew: 1
    topologyKey: kubernetes.io/hostname
    whenUnsatisfiable: ScheduleAnyway   # ทำไม่ได้ก็วางไปก่อน
    labelSelector:
      matchLabels: { app: demo }
    matchLabelKeys: [pod-template-hash] # นับเฉพาะเวอร์ชันเดียวกัน
```

## 5. เครื่องดับจริง ใช้เวลาเท่าไร

เราหยุด `lab-worker2` ทั้งเครื่องแบบไม่บอกล่วงหน้า แล้วจับเวลา

| เวลา | เกิดอะไร |
|---|---|
| 0 | เครื่องดับ มี `demo` อยู่ 2 ตัว |
| **55 วินาที** | node เป็น `NotReady` Pod ถูกถอดออกจาก Service |
| | `kubectl get pods` ยังบอกว่าสองตัวนั้น `Running` |
| **5 นาที 54 วินาที** | Pod เป็น `Terminating` และตัวใหม่เกิดที่ `lab-worker` |
| 5 นาที 58 วินาที | ครบ 3 ตัวพร้อมใช้ |

**ไม่ใช่ทันทีอย่างที่หลายคนเข้าใจ** 5 นาทีมาจาก toleration ที่ใส่ให้ทุก Pod

```console
Tolerations:  node.kubernetes.io/unreachable:NoExecute op=Exists for 300s
```

Kubernetes รอเผื่อเป็นแค่ network สะดุด สิ่งที่ต้องเตรียม

- ช่วง 55 วินาทีแรก บาง request ยังถูกส่งไปเครื่องที่ดับ ฝั่งเรียกต้องมี timeout และลองใหม่
- ระหว่าง 5 นาทีเหลือกำลังไม่เต็ม **เผื่อจำนวน Pod ให้ตัวที่เหลือรับไหว**
- แอปที่รอไม่ได้ลด `tolerationSeconds` ลง เช่น 30
- StatefulSet จะ **ไม่** สร้างตัวแทนเองตราบใดที่ไม่แน่ใจว่าตัวเก่าตายจริง เพราะสองตัวเขียน disk เดียวกันแย่กว่า ต้องมีคนยืนยัน

## 6. ปิดเครื่องซ่อมแบบตั้งใจ: drain และ PDB

```bash
kubectl drain lab-worker2 --ignore-daemonsets --delete-emptydir-data
# ซ่อมเสร็จ
kubectl uncordon lab-worker2
```

**PodDisruptionBudget** บอกว่าห้ามเหลือน้อยกว่ากี่ตัว

```yaml
kind: PodDisruptionBudget
spec:
  minAvailable: 2
  selector:
    matchLabels: { app: demo }
```

```console
evicting pod shop/demo-6f854697b7-z5xr6
evicting pod shop/demo-6f854697b7-gq9kh
error when evicting pods/"demo-6f854697b7-gq9kh" (will retry after 5s):
  Cannot evict pod as it would violate the pod's disruption budget.
evicting pod shop/demo-6f854697b7-gq9kh
node/lab-worker2 drained
```

ข้อความ error นี้คือสิ่งที่ต้องการ มันรอให้ตัวแทนพร้อมก่อนจึงย้ายตัวที่สอง เรายิง request ตลอดการ drain **14,655 ครั้ง ไม่พลาดเลย**

สองเรื่องที่ตามมา

- **uncordon แล้ว Pod ไม่ย้ายกลับ** ทั้งสามตัวอยู่ `lab-worker` เครื่องเดียว ใช้ `rollout restart` เพื่อกระจายใหม่
- **PDB ที่เข้มเกินทำให้ drain ไม่ได้ตลอดไป** มี Pod เดียวแต่ตั้ง `minAvailable: 1`

```console
NAME   MIN AVAILABLE   ALLOWED DISRUPTIONS
one    1               0
error when evicting pods/"demo-566bb6446f-4pm8q": global timeout reached: 8s
```

คนดูแล cluster จะอัปเดตเครื่องไม่ได้ `ALLOWED DISRUPTIONS 0` คือสัญญาณเตือน PDB ป้องกันเฉพาะการย้ายที่ตั้งใจ ไม่ช่วยตอนเครื่องดับเอง

## 7. เพิ่ม Pod เองเมื่อโหลดขึ้น: HPA

```yaml
kind: HorizontalPodAutoscaler
spec:
  scaleTargetRef: { apiVersion: apps/v1, kind: Deployment, name: demo }
  minReplicas: 3
  maxReplicas: 8
  metrics:
    - type: Resource
      resource:
        name: cpu
        target: { type: Utilization, averageUtilization: 70 }
```

ยิงสองชุดพร้อมกัน 50 วินาที

```console
$ kubectl get hpa demo --watch
TARGETS         REPLICAS
cpu: 27%/70%    3
cpu: 273%/70%   3      ← 21 วินาที เห็นโหลดแล้ว
cpu: 458%/70%   7      ← 35 วินาที
cpu: 267%/70%   8      ← 50 วินาที ชนเพดาน
cpu: 205%/70%   8
cpu: 14%/70%    8      ← หยุดยิงแล้ว ยังไม่ลดทันที
```

สูตรคือ *จำนวนตอนนี้ × ใช้จริง ÷ เป้าหมาย*

อ่านผลให้ครบ

1. **`%` คิดจาก requests ไม่ใช่จากเครื่อง** 458% ของ 50m คือ 229m **ไม่ตั้ง requests แล้ว HPA ทำงานไม่ได้** ขึ้น `<unknown>`
2. **ช้ากว่าโหลดราวครึ่งนาที** ช่วยตอนคนค่อย ๆ เพิ่ม ไม่ช่วยตอนคนมาพร้อมกันในวินาทีเดียว จึงต้องมี `minReplicas` เผื่อไว้
3. **ชนเพดานแล้วยัง 205%** คนใช้ยังเจอความช้า ตั้งแจ้งเตือนเมื่ออยู่ที่เพดานนาน
4. **ลดช้าโดยตั้งใจ** ค่าเริ่มต้นรอ 5 นาที กันการเพิ่มลดสลับไปมา
5. **ลบ `replicas` ออกจากไฟล์ Deployment เมื่อใช้ HPA** ไม่อย่างนั้นทุกครั้งที่ `apply` จำนวนจะถูกดึงกลับ

HPA เพิ่ม Pod แต่ไม่เพิ่มเครื่อง เครื่องเต็มแล้ว Pod ใหม่จะ `Pending` การเพิ่มเครื่องเป็นงานของ Cluster Autoscaler หรือ Karpenter บน cloud

## 8. แบ่งกันใช้หลายทีม

[`quota.yaml`](../../labs/k8s/examples/quota.yaml) ตั้งเพดานของ namespace และค่าเริ่มต้นให้คนที่ลืมใส่ เราขอ 12 ตัว

```console
NAME   READY   UP-TO-DATE   AVAILABLE
demo   10/12   10           10

Warning  FailedCreate  exceeded quota: team, requested: pods=1,requests.cpu=100m,
         used: pods=10,requests.cpu=1, limited: pods=10,requests.cpu=1
```

ไม่มี Pod `Pending` ให้เห็นเลย เพราะ **ถูกปฏิเสธตั้งแต่ก่อนสร้าง** ข้อความอยู่ที่ ReplicaSet

## 9. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ผลลัพธ์ทั้งหมดรันจริง HPA, drain รันซ้ำบน GitHub Actions ด้วย ตัวเลข CPU ขึ้นกับเครื่อง ยังไม่ได้ลอง: affinity, Cluster Autoscaler, พฤติกรรม StatefulSet ตอนเครื่องดับ และการปรับ `tolerationSeconds`

## แบบฝึก

1. หาค่า requests ที่เหมาะกับ `demo` จาก `kubectl top` ตอนว่างและตอนถูกยิง
2. ตั้ง CPU limit 100m แล้ววัดด้วย `load.sh` เทียบกับไม่ตั้ง
3. drain เครื่องหนึ่งระหว่างยิง ต้องได้ 0 ครั้งที่พลาด
4. ใช้ HPA แล้วหาว่าใช้เวลากี่วินาทีจากเริ่มยิงถึงมี Pod ใหม่พร้อม
5. **ทำให้พัง:** `docker pause lab-worker2` แล้วจับเวลาตามตารางหัวข้อ 5 เสร็จแล้ว `docker unpause`
6. **โจทย์ซ่อม:** แอปช้าเป็นพัก ๆ ไม่มี error CPU ของเครื่องใช้ไป 20% Pod ไม่เคย restart

<details><summary>แนวตอบข้อ 6</summary>

ดู `nr_throttled` ใน `cpu.stat` หรือ metric ชื่อ throttling ถ้าสูงแปลว่าชน CPU limit เครื่องว่างแต่ Pod ถูกห้ามใช้ เพิ่มหรือเอา CPU limit ออก
</details>

## เช็กความเข้าใจ

1. Pod ใช้ memory เกิน limit กับใช้ CPU เกิน limit ต่างกันอย่างไร
2. เครื่องใช้ CPU จริง 10% แต่ Pod ใหม่ `Pending` เพราะ CPU ไม่พอ เป็นไปได้อย่างไร
3. เครื่องดับ อีกนานเท่าไร Pod ใหม่จึงเกิด และทำไม
4. HPA ขึ้น `<unknown>/70%` ตรวจอะไร

<details><summary>เฉลย</summary>

1. memory ถูกฆ่า (`OOMKilled`) ส่วน CPU ถูกหน่วงให้ช้าโดยไม่มีข้อความ
2. ตัดสินจากยอดจอง ไม่ใช่การใช้จริง
3. ราว 6 นาที รู้ว่าดับราว 1 นาที แล้วรออีก 5 นาทีเผื่อเครื่องกลับมา
4. มี metrics-server ไหม และ container ตั้ง requests หรือยัง
</details>

## อ่านต่อ

- [Resource management](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)
- [Horizontal Pod Autoscaling](https://kubernetes.io/docs/concepts/workloads/autoscaling/horizontal-pod-autoscale/) · [Disruptions](https://kubernetes.io/docs/concepts/workloads/pods/disruptions/)

[← 8.6](6-storage-jobs.md) · [ถัดไป: 8.8 ความปลอดภัย →](8-security.md)
