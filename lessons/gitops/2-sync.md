# 9.2 Sync: สถานะ, prune, selfHeal และการลบ

**จบตอนนี้ทำได้:** อ่านสถานะของ Argo CD ถูก เลือกเปิด `prune` กับ `selfHeal` อย่างรู้ผล และไม่เผลอลบระบบทั้งชุด

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [9.1](1-start.md)

## 1. สองสถานะที่ตอบคนละคำถาม

| | ถามว่า | ค่า |
|---|---|---|
| **Sync** | cluster ตรงกับ Git ไหม | `Synced`, `OutOfSync`, `Unknown` |
| **Health** | ของใน cluster ทำงานไหม | `Healthy`, `Progressing`, `Degraded`, `Suspended`, `Missing` |

จับคู่กันแล้วได้ความหมาย

| Sync | Health | แปลว่า | ไปดูที่ |
|---|---|---|---|
| Synced | Healthy | ปกติ | – |
| **Synced** | **Progressing / Degraded** | Git สั่งของที่ใช้ไม่ได้ | Pod, log, event |
| OutOfSync | Healthy | มีคนแก้ด้วยมือ หรือยังไม่ sync | `argocd app diff` |
| OutOfSync | Missing | ยังไม่เคยสร้าง หรือสร้างไม่ผ่าน | ข้อความในช่อง MESSAGE |
| Unknown | อะไรก็ได้ | อ่าน Git หรือ render ไม่ได้ | ช่อง CONDITION |

**กับดักที่พบบ่อยที่สุดคือแถวที่สอง** เราใส่ `demo:9` ซึ่งไม่มีจริง

```console
Sync Status:        Synced to main (76c92a7)
Health Status:      Progressing

NAME                    READY   STATUS         RESTARTS   AGE
demo-6f854697b7-t8hlf   1/1     Running        0          28s
demo-79c4bbc5f9-wd8cp   0/1     ErrImagePull   0          9s
```

`Synced` เขียวสนิท เพราะ cluster ตรงกับ Git จริง Git ต่างหากที่ผิด ส่วนผู้ใช้ไม่รู้สึกอะไร เพราะ rolling update ของ Kubernetes ไม่ปิดตัวเก่าจนกว่าตัวใหม่จะพร้อม ([8.4](../k8s/4-release.md)) Health จะเปลี่ยนเป็น `Degraded` เมื่อเลย `progressDeadlineSeconds` ซึ่งค่าเริ่มต้นคือ 10 นาที

## 2. แก้ด้วยมือแล้วเกิดอะไร

ตอนนี้ `shop-dev` ยังเป็นแบบ Manual ลองเป็นคนที่แก้ระบบตอนตีสอง

```bash
kubectl -n dev scale deployment demo --replicas=3
argocd app diff shop-dev
```

```console
===== apps/Deployment dev/demo ======
<   replicas: 3
---
>   replicas: 1
```

ซ้ายคือของจริง ขวาคือ Git สภาพแบบนี้เรียกว่า **drift** Argo CD เห็นทันทีเพราะมันเฝ้า cluster ตลอด แต่ยังไม่ทำอะไร

## 3. เปิดอัตโนมัติ แต่ยังไม่ครบ

```bash
kubectl -n argocd patch application shop-dev --type merge \
  --patch '{"spec":{"syncPolicy":{"automated":{}}}}'
```

หลายคนคิดว่าตอนนี้ครบแล้ว รอดูสองนาที

```console
Sync Policy:        Automated
Sync Status:        OutOfSync from main (8644111)

NAME   READY   UP-TO-DATE   AVAILABLE   AGE
demo   3/3     3            3           115s
```

ยังเป็น 3 อยู่ `automated` เปล่า ๆ แปลว่า "sync เมื่อ **Git** เปลี่ยน" เท่านั้น ค่าเริ่มต้นปิดไว้สองอย่างเพื่อความปลอดภัย

| ตัวเลือก | ปิดอยู่ (ค่าเริ่มต้น) | เปิดแล้ว |
|---|---|---|
| `selfHeal` | แก้ cluster ด้วยมือ → ขึ้น OutOfSync เฉย ๆ | แก้กลับให้ตรง Git |
| `prune` | ลบไฟล์จาก Git → ของใน cluster **ยังอยู่** | ลบตาม |

### prune

เราเพิ่ม ConfigMap ชื่อ `banner` แล้วลบออกจาก Git

```console
Sync Policy:        Automated
Sync Status:        OutOfSync from main (08c1653)
       ConfigMap    dev        banner  OutOfSync
```

ของที่ลบไปแล้วใน Git ยังอยู่ใน cluster ปล่อยไว้นาน ๆ จะมี Ingress เก่าที่ยังเปิดรับคน กับ CronJob ที่ไม่มีใครรู้ว่ามี

> **กับดัก:** เปิด `prune` ทีหลัง ของที่ค้างอยู่**ไม่ถูกลบทันที** เราเปิดแล้ว `banner` ยังอยู่ เพราะ commit นี้ sync ไปแล้ว ต้องมี commit ใหม่ หรือสั่ง `argocd app sync shop-dev --prune` หนึ่งครั้ง

### selfHeal

```bash
kubectl -n argocd patch application shop-dev --type merge \
  --patch '{"spec":{"syncPolicy":{"automated":{"prune":true,"selfHeal":true}}}}'
kubectl -n dev scale deployment demo --replicas=3
```

```console
19:37:34.3 demo   1/3
19:37:34.9 demo   1/1
```

กลับเป็น 1 ในไม่ถึงวินาที ลองแรงกว่านั้น ลบ Deployment ทั้งตัว

```console
deployment.apps "demo" deleted from dev namespace
19:37:40.4 Error from server (NotFound): deployments.apps "demo" not found
19:37:41.5 demo   0/1
19:37:43.8 demo   1/1
```

สร้างคืนใน 1 วินาที พร้อมใช้ใน 3 วินาที

### แล้วตอนเหตุด่วนจะแก้อย่างไร

เมื่อเปิด `selfHeal` แล้ว `kubectl edit` ตอนตีสองไม่มีผล นี่คือสิ่งที่เราต้องการ แต่ต้องตกลงทางออกไว้ล่วงหน้า

1. **แก้ผ่าน Git** เร็วกว่าที่คิด ดูตัวเลขใน[ตอน 9.4](4-rollback.md)
2. ถ้าต้องทดลองกับของจริงหลายอย่าง ปิดอัตโนมัติของแอปนั้นชั่วคราว (`argocd app set shop-dev --sync-policy none`) แล้ว**เปิดคืน** ถ้าแอปถูกสร้างจาก Git อีกที ([9.6](6-platform.md)) ต้องปิดที่ต้นทาง ไม่อย่างนั้นจะถูกเปิดคืนเอง

## 4. Git เปลี่ยนแล้วนานแค่ไหนกว่าจะถึง

Argo CD ถาม Git เป็นรอบ ค่าเริ่มต้นคือทุก 120 วินาที บวกสุ่มอีกไม่เกิน 60 วินาที เพื่อไม่ให้ทุกแอปถามพร้อมกัน ([argocd-cm](https://github.com/argoproj/argo-cd/blob/v3.6.7/docs/operator-manual/argocd-cm.yaml)) เรา push แล้วจับเวลา 90 วินาทียังไม่เห็น

ให้ Git เป็นฝ่ายบอกแทน ด้วย webhook

```bash
./git-server.sh webhook
```

| วิธี | ตั้งแต่ push จนเริ่มเปลี่ยน |
|---|---|
| รอรอบ | สูงสุดราว 3 นาที (เราวัดได้ว่าเกิน 90 วินาที) |
| webhook | **1.6 วินาที** |

webhook ช่วยให้เร็ว รอบถามยังทำงานอยู่เป็นตัวสำรอง ถ้า webhook หายไปหนึ่งครั้งก็แค่ช้า ไม่ใช่หลุด ระบบจริงต้องตั้ง [secret ของ webhook](https://argo-cd.readthedocs.io/en/stable/operator-manual/webhook/) ด้วย ไม่อย่างนั้นใครก็เรียกให้ Argo CD ทำงานหนักได้

**ห้ามแก้ปัญหาความช้าด้วยการลดรอบเหลือไม่กี่วินาที** ทุกแอปจะถาม Git ถี่ขึ้นพร้อมกัน

## 5. เมื่อมีเจ้าของอื่นถูกต้องอยู่แล้ว: HPA

HPA เปลี่ยน `replicas` ตามโหลด ส่วน Git บอกว่า 1 เปิด `selfHeal` ไว้ก็ตีกัน HPA เพิ่ม Argo CD ลด ไม่จบ

**ทางที่ดีที่สุด: ลบ `replicas` ออกจาก Git** เราเอาออกแล้ว scale เป็น 3

```console
NAME   READY
web    3/3
Sync Status:        Synced
```

Argo CD ไม่เทียบช่องที่ Git ไม่ได้พูดถึง

ถ้าลบไม่ได้ เช่น Helm chart ของคนอื่นใส่มาเสมอ ใช้ `ignoreDifferences`

```yaml
spec:
  ignoreDifferences:
    - { group: apps, kind: Deployment, jsonPointers: [/spec/replicas] }
```

> **กับดัก:** ใส่แค่นี้ยังไม่พอ เราทดลอง scale เป็น 3 แล้วมันอยู่ได้ สถานะ `Synced` ดูเหมือนจบ จากนั้น push image ใหม่
>
> ```console
> หลัง scale 10 s:        3 demo:1
> หลัง push image ใหม่:   1 demo:2
> ```
>
> **ทุกครั้งที่ deploy จำนวนกลับไปเป็น 1** `ignoreDifferences` มีผลตอนเทียบ ไม่ใช่ตอน apply ระบบที่มีโหลดสูงจะเหลือ Pod ตัวเดียวกลางวัน ต้องเพิ่มอีกบรรทัด
>
> ```yaml
>   syncPolicy:
>     syncOptions: [RespectIgnoreDifferences=true]
> ```
>
> ```console
> RespectIgnoreDifferences แล้ว push:   3 demo:1
> ```

## 6. ลบทุกอย่างโดยไม่ตั้งใจ

เปิด `prune` แล้ว คำถามที่ควรกลัวคือ "ถ้าโฟลเดอร์ว่างล่ะ" เราลองเขียน `resources: []`

```console
CONDITION  MESSAGE
SyncError  Skipping sync attempt to [f3402a8…]: auto-sync will wipe out all resources

NAME   READY   UP-TO-DATE   AVAILABLE
demo   1/1     1            1
```

Argo CD ไม่ยอมทำ เว้นแต่ตั้ง `allowEmpty: true` **แต่มันกันเฉพาะกรณีเหลือศูนย์** ถ้าเหลือหนึ่งชิ้นจากห้า อีกสี่ชิ้นถูกลบตามปกติ ของที่เสียไม่ได้ให้กันเป็นรายชิ้น

```yaml
metadata:
  annotations:
    argocd.argoproj.io/sync-options: Prune=false
```

ใช้กับ PersistentVolumeClaim ของ database และ Namespace

## 7. ลบตัว Application แล้วของจริงหายไหม

ขึ้นกับบรรทัดเดียว

| | ลบ Application แล้ว |
|---|---|
| ไม่มี finalizer | แอปยังรันต่อ แค่ไม่มีใครดูแล |
| มี `resources-finalizer.argocd.argoproj.io` | **ลบทุกอย่างตาม รวมทั้ง namespace** |

เราลองทั้งสองแบบ แบบแรก Deployment ยังอยู่ พอสร้าง Application กลับมาก็ขึ้น `Synced` ทันทีโดยไม่สร้างใหม่ แบบที่สองหายหมดใน 15.8 วินาที

```console
Error from server (NotFound): namespaces "dev" not found
```

> **คำสั่ง `argocd app delete` กับปุ่ม Delete ในหน้าเว็บลบแบบที่สองเป็นค่าเริ่มต้น** ต่างจาก `kubectl delete application` ที่ดูตาม finalizer อ่านคำถามยืนยันทุกครั้ง ถ้าแค่ต้องการเลิกดูแล ใช้ `argocd app delete shop-dev --cascade=false`

## 8. ตั้งค่าแบบไหนดี

| environment | automated | prune | selfHeal |
|---|---|---|---|
| dev, staging | ✓ | ✓ | ✓ |
| prod (เริ่มต้น) | ✓ | เปิดเมื่อมั่นใจใน CI ของ repo | ✓ |
| ของที่มีข้อมูล | ✓ | `Prune=false` รายชิ้น | ✓ |

บางทีมให้ prod กด sync เองเพราะรู้สึกปลอดภัย ข้อเสียคือ merge แล้วแต่ยังไม่เกิดผล Git จึงไม่ตรงกับความจริง และไม่มีใครแก้ drift **ด่านอนุมัติควรอยู่ที่ pull request** ไม่ใช่ที่ปุ่ม

ถ้าต้องห้าม deploy บางช่วง ใช้ [sync window](https://argo-cd.readthedocs.io/en/stable/user-guide/sync_windows/) ใน project

## แบบฝึก

1. ทำให้ `shop-dev` เป็น `OutOfSync` สามแบบที่ต่างกัน แล้วเขียนว่าแต่ละแบบแก้ที่ไหน
2. เปิด `prune` แล้วลบ Service `demo` ออกจาก Git สังเกตว่าหายเมื่อไร จากนั้น `git revert`
3. เพิ่ม HPA ให้ `shop/prod` โดยไม่ให้ตีกับ Argo CD แล้วพิสูจน์ด้วยการ push image ใหม่ระหว่างที่จำนวนถูกเพิ่มอยู่
4. ใส่ `Prune=false` ให้ StatefulSet ของ Redis เอาออกจาก Git แล้วดูสถานะ

<details><summary>แนวตอบ</summary>

1. เช่น แก้ด้วยมือ (แก้ที่ cluster หรือเปิด selfHeal), push โดยยังไม่ sync (สั่ง sync), ลบไฟล์โดยปิด prune (เปิด prune)
2. ไม่กี่วินาทีหลัง webhook มาถึง
3. ลบ `replicas` ของ prod ออกจาก Git ตัวเลขต้องไม่กลับไปที่ค่าเดิมตอน push
4. Redis ยังอยู่ แอปค้างที่ `OutOfSync` จนกว่าจะเอากลับหรือลบเอง
</details>

## เช็กความเข้าใจ

1. `Synced` และ `Degraded` พร้อมกันได้ไหม หมายความว่าอะไร
2. เปิด `automated` แล้ว มีคน `kubectl edit` จะเกิดอะไร
3. `ignoreDifferences` เรื่อง replicas ใช้ได้ดีมาสองสัปดาห์ พอ deploy แล้วเหลือ Pod เดียว เพราะอะไร
4. webhook เสีย ระบบยังอัปเดตไหม

<details><summary>เฉลย</summary>

1. ได้ cluster ตรงกับ Git แล้ว แต่สิ่งที่ Git สั่งใช้งานไม่ได้
2. ขึ้น OutOfSync และอยู่อย่างนั้น ต้องเปิด `selfHeal` จึงแก้กลับ
3. ขาด `RespectIgnoreDifferences=true` การ apply จึงเขียนค่าจาก Git ทับ
4. อัปเดต แต่ช้าลงเป็นราว 2–3 นาที ตามรอบ
</details>

## อ่านต่อ

- [Automated Sync Policy](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/) · [Sync Options](https://argo-cd.readthedocs.io/en/stable/user-guide/sync-options/)
- [Diff Customization](https://argo-cd.readthedocs.io/en/stable/user-guide/diffing/)

[← 9.1](1-start.md) · [↑ บทที่ 9](../09-gitops.md) · [ถัดไป: 9.3 โครง repo →](3-repo.md)
