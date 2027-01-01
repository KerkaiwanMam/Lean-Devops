# โจทย์ซ่อม Kubernetes 12 ข้อ

แต่ละข้อมี `broken.yaml` ที่ใช้ไม่ได้ และ `fixed.yaml` ที่แก้แล้ว เปิดในห้องของตัวเอง (`drill-1` ถึง `drill-12`) จึงไม่ชนกัน

```bash
../up.sh              # ถ้ายังไม่มี cluster
./drill.sh start 1    # เปิดโจทย์
./drill.sh check 1    # ตรวจ: สร้างลิงก์แล้วเปิด 10 ครั้งต้องเจอทุกครั้ง
./drill.sh solve 1    # ใช้เฉลย
./drill.sh clean 1    # ลบ
```

**วิธีเล่น:** เปิดโจทย์ จับเวลา ไล่ตามลำดับใน[ตอน 8.10](../../../lessons/k8s/10-debug.md) แก้ด้วย `kubectl edit` หรือแก้ไฟล์ **อย่าเปิด `broken.yaml` ก่อน** ให้หาจาก cluster เหมือนของจริง ทำซ้ำอีกสัปดาห์หน้าแบบสุ่มข้อ

| ข้อ | อาการที่เห็น | ระดับ | เป้าเวลา |
|---|---|---|---|
| 1 | Pod ไม่เปิด | ง่าย | 2 นาที |
| 2 | Pod ไม่เปิด และไม่มี log | ง่าย | 3 นาที |
| 3 | Pod เปิดแล้วตายวนไป | ง่าย | 3 นาที |
| 4 | Pod เปิดแล้วตายวนไป แต่ log ไม่บอกอะไร | กลาง | 4 นาที |
| 5 | Pod ค้าง | ง่าย | 2 นาที |
| 6 | Pod ค้าง | ง่าย | 2 นาที |
| 7 | Pod ค้าง | กลาง | 5 นาที |
| 8 | Pod พร้อม แต่เรียกไม่ได้ | กลาง | 4 นาที |
| 9 | Pod `Running` แต่ไม่เคยพร้อม | กลาง | 3 นาที |
| 10 | Pod พร้อม แต่เรียกไม่ได้ | ยาก | 5 นาที |
| 11 | ไม่มี Pod เลย | กลาง | 5 นาที |
| 12 | ทุกอย่างเขียว แต่ผู้ใช้บ่น | ยาก | 10 นาที |

เป้าเวลาเป็นของเราเอง ไม่ใช่มาตรฐานจากที่ไหน

## เฉลย

ข้อความทั้งหมดมาจากการรันจริง

### ข้อ 1

<details><summary>เปิด</summary>

```console
STATUS: ImagePullBackOff
Failed to pull image "demo:v1": ... failed to resolve reference "docker.io/library/demo:v1"
```

tag จริงคือ `1` ไม่ใช่ `v1` ข้อความยังบอกด้วยว่าไปหาที่ `docker.io` เพราะไม่ได้ระบุ registry
</details>

### ข้อ 2

<details><summary>เปิด</summary>

```console
STATUS: CreateContainerConfigError
Error: couldn't find key GREETINGS in ConfigMap drill-2/demo-config
```

key จริงคือ `GREETING` container ยังไม่ถูกสร้าง `kubectl logs` จึงตอบว่า `is waiting to start`
</details>

### ข้อ 3

<details><summary>เปิด</summary>

```console
STATUS: CrashLoopBackOff   Exit Code: 3
ModuleNotFoundError: No module named 'main'
```

`kubectl logs <pod> --previous` บอกตรง ๆ คำสั่งเปิดเป็น `main:create_app()` แต่ไฟล์ชื่อ `app` แก้ `args`
</details>

### ข้อ 4

<details><summary>เปิด</summary>

```console
Last State:  Terminated
  Reason:    OOMKilled
  Exit Code: 137
```

limit 20Mi แอปต้องใช้ราว 57Mi log ไม่บอกเพราะถูก kernel ฆ่า ต้องดู `Last State` ใน `describe`
</details>

### ข้อ 5

<details><summary>เปิด</summary>

```console
0/3 nodes are available: 1 node(s) had untolerated taint(s), 2 Insufficient cpu.
```

ขอ `cpu: "50"` คือ 50 core ตั้งใจเขียน `50m`
</details>

### ข้อ 6

<details><summary>เปิด</summary>

```console
0/3 nodes are available: 1 node(s) had untolerated taint(s), 2 node(s) didn't match Pod's node affinity/selector.
```

`nodeSelector` ขอเครื่อง Windows ดู label ที่มีด้วย `kubectl get nodes --show-labels`
</details>

### ข้อ 7

<details><summary>เปิด</summary>

```console
Pod: pod has unbound immediate PersistentVolumeClaims
PVC: storageclass.storage.k8s.io "fast-ssd" not found
```

Pod บอกแค่ว่า PVC มีปัญหา ต้อง `describe pvc` ต่อ แก้ `storageClassName` ของเดิมไม่ได้ ต้องลบ PVC แล้วสร้างใหม่ ในงานจริงต้องแน่ใจก่อนว่าไม่มีข้อมูล
</details>

### ข้อ 8

<details><summary>เปิด</summary>

```console
Selector:   app=demo-app
Endpoints:
```

`Endpoints` ว่าง Service หา Pod ไม่เจอ เพราะ Pod มี label `app=demo`
</details>

### ข้อ 9

<details><summary>เปิด</summary>

```console
READY 0/1   STATUS Running
Readiness probe failed: HTTP probe failed with statuscode: 404
```

404 แปลว่าแอปตอบแล้ว แต่ path ผิด แอปมี `/healthz` ไม่ใช่ `/health`
</details>

### ข้อ 10

<details><summary>เปิด</summary>

```console
TargetPort:  80/TCP
Endpoints:   10.244.2.132:80
```

`Endpoints` **ไม่ว่าง** จึงหลอกได้ แต่เป็น port 80 ขณะที่แอปฟังที่ 8080 เทียบเลข port ทุกครั้ง ใช้ชื่อ port แทนตัวเลขจะพลาดยากขึ้น
</details>

### ข้อ 11

<details><summary>เปิด</summary>

```console
deployment.apps/demo   0/1     0            0
replicaset: Error creating: pods "demo-..." is forbidden: violates PodSecurity "restricted:latest"
```

`describe deployment` ไม่บอกเหตุผล ต้อง `describe replicaset` แล้วเติม `securityContext` ตามที่ข้อความบอก (ตอน 8.8)
</details>

### ข้อ 12

<details><summary>เปิด</summary>

```console
ผลการเปิดลิงก์ 10 ครั้ง: [404, 404, 404, 404, 302, 302, 302, 404, 404, 404]
```

Pod 3 ตัวแต่ละตัวเก็บลิงก์ใน memory ของตัวเอง สร้างที่ตัวหนึ่ง เปิดที่อีกตัวจึงไม่เจอ ไม่มี object ไหนผิดเลย ต้องเพิ่ม Redis เป็นที่เก็บร่วม

อาการ "บางครั้งได้ บางครั้งไม่ได้" ให้สงสัยว่าหลาย Pod ไม่เหมือนกัน ลอง `kubectl scale deploy/demo --replicas=1` แล้วดูว่าหายไหม
</details>

## ตรวจทั้งชุด

`./all.sh` เปิดทุกข้อ ยืนยันว่าพังก่อนแก้ และผ่านหลังแก้ CI รันทุกครั้งที่แก้โฟลเดอร์นี้
