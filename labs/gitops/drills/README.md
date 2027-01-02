# โจทย์ซ่อม Argo CD 10 ข้อ

แต่ละข้อเป็น Application หนึ่งตัว (`drill-1` ถึง `drill-10`) กับโฟลเดอร์ `drills/N` ใน repo config ของคุณ

```bash
../up.sh              # ถ้ายังไม่มี lab
./drill.sh start 1    # เปิดโจทย์
./drill.sh check 1    # ตรวจ: ต้อง Synced, Healthy และไม่มีคำเตือน
./drill.sh solve 1    # ใช้เฉลย
./drill.sh clean 1    # ลบ
```

**วิธีเล่น:** เริ่มจาก `argocd app get drill-1` แล้วไล่ตาม[ตอน 9.9](../../../lessons/gitops/9-debug.md) แก้ manifest ด้วยการ push เข้า `../work/config` (`git pull` ก่อน) ส่วนตัว Application แก้ด้วย `kubectl -n argocd edit application drill-1` **อย่าเปิดโฟลเดอร์ `broken` ก่อน**

> ข้อ 4, 5, 7, 9 ถ้าแก้ถูกแล้วยังไม่หาย อ่านเรื่อง retry ในตอน 9.9 หัวข้อ 4

| ข้อ | อาการที่เห็น | ระดับ | เป้าเวลา |
|---|---|---|---|
| 1 | ไม่มีอะไรถูกสร้าง สถานะ `Unknown` | ง่าย | 2 นาที |
| 2 | ไม่มีอะไรถูกสร้าง สถานะ `Unknown` | ง่าย | 2 นาที |
| 3 | ไม่มีอะไรถูกสร้าง สถานะ `Unknown` | ง่าย | 3 นาที |
| 4 | `OutOfSync` และ `Missing` ลองซ้ำไปเรื่อย ๆ | ง่าย | 3 นาที |
| 5 | เคยใช้ได้ พอแก้ label แล้ว `OutOfSync` ตลอด | กลาง | 5 นาที |
| 6 | สลับ `Synced` กับ `OutOfSync` ไม่หยุด | กลาง | 5 นาที |
| 7 | `Missing` ค้างนาน ไม่มี Deployment | กลาง | 5 นาที |
| 8 | `Synced` แต่ไม่ `Healthy` | ง่าย | 2 นาที |
| 9 | ค้าง `Progressing` แล้วกลายเป็น `Degraded` | ยาก | 7 นาที |
| 10 | เอาไฟล์ออกจาก Git แล้ว ของยังอยู่ | ง่าย | 2 นาที |

เป้าเวลาเป็นของเราเอง ไม่ใช่มาตรฐานจากที่ไหน

## เฉลย

ข้อความทั้งหมดมาจากการรันจริง

### ข้อ 1

<details><summary>เปิด</summary>

```console
ComparisonError  ... drill/1: app path does not exist
```

`spec.source.path` ขาดตัว s ของจริงคือ `drills/1` สังเกตว่า Health ขึ้น `Healthy` ทั้งที่ไม่มีอะไรเลย เพราะไม่มีของให้ประเมิน **อ่าน Sync ก่อน Health เสมอ**
</details>

### ข้อ 2

<details><summary>เปิด</summary>

```console
ComparisonError  ... unable to resolve 'master' to a commit SHA: revision not found
```

repo ใช้ branch `main` แก้ `targetRevision`
</details>

### ข้อ 3

<details><summary>เปิด</summary>

```console
ComparisonError  ... `kustomize build <path to cached source>/drills/3` failed exit status 1: Error: accumulating resources: ...
```

`kustomization.yaml` อ้าง `settings.yml` แต่ไฟล์ชื่อ `settings.yaml` ทำซ้ำในเครื่องได้ด้วย `kubectl kustomize drills/3` ซึ่ง CI ของ repo config ควรจับได้ก่อน merge
</details>

### ข้อ 4

<details><summary>เปิด</summary>

```console
namespaces "gdrill-4" not found. Retrying attempt #2 at ...
```

Argo CD ไม่สร้าง namespace ให้เอง เพิ่ม `syncOptions: [CreateNamespace=true]` หรือใส่ไฟล์ Namespace ใน Git
</details>

### ข้อ 5

<details><summary>เปิด</summary>

```console
Deployment.apps "web" is invalid: spec.selector: Invalid value: ... field is immutable
```

`selector` ของ Deployment แก้ไม่ได้หลังสร้าง เฉลยคือคืน selector เดิม แล้วเพิ่ม label ใหม่ที่ Pod อย่างเดียว ถ้าจำเป็นต้องเปลี่ยนจริง ให้สร้าง Deployment ชื่อใหม่แล้วค่อยย้าย traffic การลบแล้วสร้างใหม่ทำให้ระบบหยุด
</details>

### ข้อ 6

<details><summary>เปิด</summary>

```console
SharedResourceWarning  Deployment/web is part of applications argocd/drill-6 and drill-6-copy
```

Application สองตัวชี้โฟลเดอร์เดียวกัน ต่างฝ่ายต่างเขียนทับว่าเป็นของตัวเอง ลบตัวที่เกินออก (ไม่มี finalizer ของจริงจึงไม่หายตาม)
</details>

### ข้อ 7

<details><summary>เปิด</summary>

```console
waiting for completion of hook batch/Job/prepare
KeyError: 'TARGET_DB'
```

Job แบบ PreSync ล้ม แอปจึงไม่ถูกสร้างเลย ดู `kubectl -n gdrill-7 logs job/prepare` แล้วเพิ่มตัวแปรที่ขาด
</details>

### ข้อ 8

<details><summary>เปิด</summary>

```console
Synced  Progressing   "successfully synced (all tasks run)"
web-79fc566cc7-h447w   0/1   ErrImagePull
```

tag คือ `2` ไม่ใช่ `v2` Argo CD ทำงานของมันครบแล้ว ปัญหาอยู่ที่ Kubernetes ไล่ต่อแบบตอน 8.10
</details>

### ข้อ 9

<details><summary>เปิด</summary>

```console
web-6697996698-8jq5m   0/1   CreateContainerConfigError
ConfigMap  gdrill-9  settings  OutOfSync  Missing
```

ล็อกกันเอง: Deployment (wave 0) ต้องใช้ ConfigMap แต่ ConfigMap อยู่ wave 1 ซึ่งรอให้ wave 0 พร้อมก่อน ย้าย ConfigMap ไป wave `-1` กฎคือ **ของที่ถูกใช้ต้องอยู่ wave ก่อนหน้าหรือเท่ากับคนใช้**
</details>

### ข้อ 10

<details><summary>เปิด</summary>

`automated: {}` ไม่มี `prune` จึงไม่ลบให้ สถานะขึ้น `OutOfSync` ตลอด เปิด `prune: true`
</details>
