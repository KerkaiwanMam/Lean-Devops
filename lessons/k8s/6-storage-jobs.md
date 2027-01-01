# 8.6 ข้อมูลที่ต้องอยู่ต่อ และงานแบบอื่น

**จบตอนนี้ทำได้:** รัน Redis โดยข้อมูลไม่หายเมื่อ Pod ถูกแทนที่ รู้ว่าลบอะไรแล้วข้อมูลหายจริง และเลือกชนิดงานให้ถูก (StatefulSet, Job, CronJob, DaemonSet)

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [8.2](2-workloads.md), [4.3 Volume](../docker/3-data.md)

## 1. สามระดับความทน

| เขียนไว้ที่ | container restart | Pod ถูกแทนที่ | ใช้กับ |
|---|---|---|---|
| ใน container | หาย | หาย | ไม่ควรเก็บอะไร |
| `emptyDir` | อยู่ | หาย | ไฟล์ชั่วคราว, cache, แชร์ใน Pod |
| `persistentVolumeClaim` | อยู่ | **อยู่** | ข้อมูลจริง |

พิสูจน์ด้วย [`pvc.yaml`](../../labs/k8s/examples/pvc.yaml) Pod เติมหนึ่งบรรทัดลงสองที่ทุกครั้งที่เปิด

```console
# ครั้งแรก
        1 /data/log      ← PVC
        1 /tmp2/log      ← emptyDir
# ลบ Pod แล้วสร้างใหม่
        2 /data/log
        1 /tmp2/log
```

## 2. PVC, PV, StorageClass: ทำไมมีสามชั้น

คนเขียนแอปไม่ควรต้องรู้ว่า disk มาจากไหน จึงแบ่งหน้าที่กัน

| Object | ใครเขียน | เปรียบเทียบ |
|---|---|---|
| **PersistentVolumeClaim** (PVC) | คนเขียนแอป | ใบขอห้องเก็บของ 10 ตารางเมตร |
| **StorageClass** | ผู้ดูแล cluster | แบบห้องที่มีให้เลือก |
| **PersistentVolume** (PV) | ระบบสร้างให้ | ห้องที่ได้จริง |

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: notes
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests: { storage: 100Mi }
```

```console
$ kubectl get pvc          # ทันทีหลังสร้าง
NAME    STATUS    VOLUME   CAPACITY   STORAGECLASS
notes   Pending                       standard

$ kubectl get pvc,pv       # หลังมี Pod มาใช้
persistentvolumeclaim/notes   Bound   pvc-a178f567-...   100Mi   RWO   standard
persistentvolume/pvc-a178...  100Mi   RWO   Delete   Bound   c/notes   standard
```

`Pending` ตอนแรก **ไม่ใช่ปัญหา** StorageClass ตั้งเป็น `WaitForFirstConsumer` คือรอรู้ก่อนว่า Pod อยู่เครื่องไหน แล้วค่อยสร้าง disk ใกล้ ๆ

### ค่าที่ต้องรู้

- **`ReadWriteOnce`** ใช้ได้จาก *node เดียว* (ไม่ใช่ Pod เดียว) disk บน cloud ส่วนใหญ่เป็นแบบนี้ **`ReadWriteMany`** หลาย node ต้องใช้ระบบไฟล์ผ่าน network เช่น EFS **`ReadWriteOncePod`** Pod เดียวจริง ๆ
- **Reclaim policy `Delete`** (ค่าเริ่มต้นของ StorageClass ส่วนใหญ่) **ลบ PVC เท่ากับลบข้อมูล** ข้อมูลสำคัญเปลี่ยนเป็น `Retain`
- disk ของ cloud อยู่ใน Availability Zone เดียว Pod ที่ใช้จึงย้ายข้าม zone ไม่ได้ เป็นสาเหตุของ `Pending` ที่พบบ่อยหลัง zone มีปัญหา
- แก้ `storageClassName` หลังสร้างไม่ได้ เราลองแล้วได้ `spec is immutable after creation`

## 3. StatefulSet: เมื่อแต่ละตัวไม่เหมือนกัน

Pod ของ Deployment แทนกันได้หมด แต่ database แต่ละตัวมีข้อมูลของตัวเอง **StatefulSet** ให้สามอย่างที่ Deployment ไม่มี

1. ชื่อคงที่เรียงเลข `redis-0`, `redis-1`, `redis-2`
2. disk ของตัวเอง กลับมาเกิดใหม่ได้ disk เดิม
3. เปิดและปิดตามลำดับ

[`redis.yaml`](../../labs/k8s/kustomize/base/redis.yaml) ใช้แบบนี้

```yaml
kind: StatefulSet
spec:
  serviceName: redis            # Service แบบ headless
  volumeClaimTemplates:         # สร้าง PVC ให้ตัวละอัน
    - metadata: { name: data }
      spec:
        accessModes: [ReadWriteOnce]
        resources:
          requests: { storage: 100Mi }
```

```console
$ kubectl exec redis-0 -- redis-cli set hello world
OK
$ kubectl delete pod redis-0
$ kubectl exec redis-0 -- redis-cli get hello
world
```

ชื่อเดิม ข้อมูลเดิม แต่ละตัวมีชื่อ DNS ของตัวเองด้วย เช่น `redis-1.redis`

### ลบแล้วข้อมูลหายไหม

```console
$ kubectl delete statefulset redis
$ kubectl get pvc
NAME           STATUS   CAPACITY   STORAGECLASS
data-redis-0   Bound    100Mi      standard
```

**ลบ StatefulSet หรือลดจำนวน PVC ยังอยู่** เราขยายเป็น 3 แล้วลดเหลือ 1 PVC ยังมีครบสามอัน เป็นการป้องกันข้อมูลหาย แต่บน cloud แปลว่ายังจ่ายค่า disk อยู่ ต้องลบ PVC เองเมื่อแน่ใจ

แต่ **ลบ namespace แล้ว PVC ไปด้วย** ตาม reclaim policy

### เปิด 3 ตัวไม่ได้แปลว่าได้ cluster

StatefulSet ให้แค่ชื่อกับ disk Redis สามตัวข้างบนเป็น **ฐานข้อมูลสามอันที่ไม่รู้จักกัน** ไม่มีการคัดลอกข้อมูล การสำรอง การเลือกตัวหลัก เป็นงานของโปรแกรมหรือ **operator**

> **ควรรัน database ใน Kubernetes ไหม** ถ้าใช้ cloud เริ่มที่บริการสำเร็จรูป (RDS) ก่อน ทีมที่ยังไม่เคยซ้อมกู้ database บน Kubernetes ไม่ควรเริ่มกับ production ไม่ว่าทางไหน ต้องมี backup แยก PVC ไม่ใช่ backup

## 4. งานที่ทำแล้วจบ: Job

Deployment ถือว่าโปรแกรมที่จบคือโปรแกรมที่พัง แล้วเปิดใหม่ งานอย่าง migration หรือสรุปรายงานต้องใช้ **Job**

```yaml
kind: Job
spec:
  backoffLimit: 2                # ลองใหม่ได้ 2 ครั้ง
  ttlSecondsAfterFinished: 600   # ลบตัวเองหลังจบ 10 นาที
  template:
    spec:
      restartPolicy: Never
```

ผลจาก [`batch.yaml`](../../labs/k8s/examples/batch.yaml)

```console
NAME           STATUS     COMPLETIONS   DURATION
always-fails   Failed     0/1           36s
once           Complete   1/1           5s

pod/always-fails-87zgm   0/1   Error
pod/always-fails-nqdcs   0/1   Error
pod/always-fails-g8mgc   0/1   Error

Warning  BackoffLimitExceeded  Job has reached the specified backoff limit
```

ลอง 1 + 2 = 3 ครั้ง ห่างกันมากขึ้นเรื่อย ๆ (10 แล้ว 20 วินาที) `restartPolicy: Never` เก็บ Pod ที่พังไว้ให้อ่าน log ทุกครั้ง ถ้าใช้ `OnFailure` จะเปิดใหม่ใน Pod เดิม

**งานต้องรันซ้ำได้โดยผลไม่เพี้ยน** เพราะ Kubernetes อาจรันมากกว่าหนึ่งครั้ง เช่น เครื่องดับหลังทำเสร็จแต่ก่อนรายงาน

## 5. งานตามเวลา: CronJob

```yaml
kind: CronJob
spec:
  schedule: "0 3 * * *"
  timeZone: Asia/Bangkok          # ไม่ใส่ = เวลาของ control plane มักเป็น UTC
  concurrencyPolicy: Forbid       # รอบก่อนยังไม่จบ ข้ามรอบนี้
  successfulJobsHistoryLimit: 3
  failedJobsHistoryLimit: 1
```

ค่าเริ่มต้นของ `concurrencyPolicy` คือ `Allow` งานสำรองข้อมูลที่ช้ากว่ารอบจะซ้อนกันจน database ล่ม **งานที่แตะข้อมูลใช้ `Forbid`**

CronJob ที่เงียบหายเป็นปัญหาที่ไม่มีใครเห็น ตั้งแจ้งเตือนว่า "ไม่สำเร็จมานานเกินกำหนด" ไม่ใช่แค่ "ล้ม" (บท 10)

ลองทันทีโดยไม่รอเวลา

```bash
kubectl create job --from=cronjob/every-minute test-now
```

## 6. ทุกเครื่องต้องมีหนึ่งตัว: DaemonSet

ใช้กับตัวเก็บ log, ตัววัดค่าเครื่อง, network plugin เพิ่ม node เมื่อไร ได้เองทันที

```console
NAME       DESIRED   CURRENT   READY
per-node   2         2         2
```

มี 3 node แต่ได้ 2 เพราะ control plane มี **taint** กันไว้ (ตอน 8.7)

## 7. เลือกอะไร

| งาน | ใช้ |
|---|---|
| เว็บ, API, worker ที่แทนกันได้ | Deployment |
| database, queue ที่แต่ละตัวมีข้อมูล | StatefulSet หรือบริการของ cloud |
| ทำครั้งเดียวจบ | Job |
| ทำตามเวลา | CronJob |
| ต้องมีทุกเครื่อง | DaemonSet |

## 8. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ทุกผลลัพธ์รันจริงบน kind ซึ่งใช้ disk ของเครื่องแทน disk บน cloud ยังไม่ได้ลอง: `ReadWriteMany`, `Retain`, disk ข้าม zone, `create job --from` และ operator

## แบบฝึก

1. ใส่ข้อมูลใน Redis ลบ Pod แล้วพิสูจน์ว่ายังอยู่
2. เปลี่ยน Redis จาก StatefulSet เป็น Deployment ที่ใช้ PVC เดียว แล้ว rolling update ดูว่าเกิดอะไร
3. เขียน Job ที่ใส่ข้อมูลเริ่มต้นลง Redis รันซ้ำสองครั้งแล้วผลต้องเหมือนเดิม
4. เขียน CronJob สำรอง Redis ทุกชั่วโมงลง PVC อีกอัน เก็บ 24 ไฟล์ล่าสุด แล้วซ้อมกู้
5. **ทำให้พัง:** สร้าง CronJob ทุกนาทีที่ใช้เวลา 3 นาที ด้วย `Allow` แล้วเปลี่ยนเป็น `Forbid`
6. **โจทย์ซ่อม:** PVC ค้าง `Pending` ไล่อย่างไร

<details><summary>แนวตอบข้อ 2 และ 6</summary>

ข้อ 2: ตัวใหม่เปิดก่อนตัวเก่าปิด ถ้าอยู่คนละ node จะต่อ disk ไม่ได้ ถ้าอยู่เครื่องเดียวกัน Redis สองตัวเขียนไฟล์เดียวกัน ข้อมูลเสียได้ ต้องใช้ `strategy: Recreate`

ข้อ 6: `kubectl describe pvc` ก่อน ถ้าบอก `waiting for first consumer` แปลว่ายังไม่มี Pod ใช้ ถ้าบอก `storageclass ... not found` แปลว่าชื่อผิด ดูชื่อที่มีด้วย `kubectl get storageclass`
</details>

## เช็กความเข้าใจ

1. ลบ StatefulSet แล้วข้อมูลหายไหม ลบ PVC ล่ะ
2. `replicas: 3` กับ Redis ได้ระบบที่ทนเครื่องพังไหม
3. ทำไมใช้ Deployment กับงาน migration ไม่ได้
4. PVC ที่ `Pending` เป็นปัญหาเสมอไหม

<details><summary>เฉลย</summary>

1. ลบ StatefulSet ไม่หาย ลบ PVC หายถ้า reclaim policy เป็น `Delete`
2. ไม่ ได้สามตัวที่ข้อมูลไม่เหมือนกัน
3. โปรแกรมจบแล้วถูกเปิดใหม่ วนไปไม่หยุด
4. ไม่ ถ้าเป็น `WaitForFirstConsumer` และยังไม่มี Pod ใช้
</details>

## อ่านต่อ

- [Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/) · [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)
- [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/) · [CronJob](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/)

[← 8.5](5-config.md) · [ถัดไป: 8.7 ทรัพยากรและการขยาย →](7-scheduling.md)
