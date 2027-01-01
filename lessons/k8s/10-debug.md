# 8.10 ไล่ปัญหาใน Kubernetes

**จบตอนนี้ทำได้:** เห็นอาการแล้วรู้ว่าต้องดูที่ไหนต่อโดยไม่เดา เข้าไปตรวจ container ที่ไม่มีเครื่องมืออะไรเลย และซ่อมโจทย์ 12 ข้อได้

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + โจทย์ 2–3 ชั่วโมง · **ต้องรู้ก่อน:** [8.1](1-start.md) ถึง [8.8](8-security.md)

## 1. ถามสี่ข้อตามลำดับ

คำขอหนึ่งครั้งต้องผ่านทุกชั้น หาชั้นแรกที่ขาด ทุกอย่างหลังจากนั้นเป็นผลพวง

```mermaid
flowchart TD
  A{มี Pod ไหม} -- ไม่มี --> A1[describe replicaset<br/>quota, Pod Security]
  A -- มี --> B{Pod เป็น Running ไหม}
  B -- Pending --> B1[describe pod<br/>ทรัพยากร, taint, PVC]
  B -- เปิดไม่ขึ้น --> B2[describe pod<br/>image, config]
  B -- ตายวน --> B3[logs --previous<br/>แล้วดู Last State]
  B -- Running --> C{READY ครบไหม}
  C -- ไม่ครบ --> C1[describe pod<br/>readiness probe]
  C -- ครบ --> D{Service มี Endpoints<br/>และ port ถูกไหม}
  D -- ไม่ --> D1[เทียบ selector กับ label<br/>targetPort กับ port ของแอป]
  D -- ใช่ --> E[NetworkPolicy, Gateway<br/>หรือตัวแอปเอง]
```

คำสั่งที่ใช้เกือบทุกครั้ง

```bash
kubectl get deploy,rs,pods,svc,pvc              # ภาพรวม
kubectl describe pod <pod>                      # อ่าน Events ท้ายสุดก่อน
kubectl logs <pod> --previous                   # log ของรอบที่ตายไป
kubectl events --types=Warning                  # เรื่องผิดปกติทั้ง namespace
kubectl describe service demo                   # Selector, TargetPort, Endpoints
```

## 2. สถานะบอกว่าต้องดูที่ไหน

| เห็น | แปลว่า | ดูที่ |
|---|---|---|
| ไม่มี Pod | ถูกปฏิเสธก่อนสร้าง | `describe replicaset` |
| `Pending` | ไม่มีเครื่องที่ลงได้ | `describe pod` |
| `Pending` และ **ไม่มี event** | scheduler ไม่ทำงาน | Pod ใน `kube-system` |
| `ContainerCreating` นาน | volume หรือ network ยังไม่พร้อม | `describe pod` |
| `ImagePullBackOff` | ชื่อ, tag หรือสิทธิ์ | `describe pod` |
| `CreateContainerConfigError` | ConfigMap/Secret หรือ `securityContext` | `describe pod` |
| `CrashLoopBackOff` | โปรแกรมจบเองซ้ำ ๆ | `logs --previous` |
| `OOMKilled` | memory เกินเพดาน | `describe` ช่อง Last State |
| `Running` แต่ `0/1` | readiness ไม่ผ่าน | `describe pod` |
| `Terminating` ค้าง | เครื่องดับ หรือมี finalizer | `get node`, `get pod -o yaml` |

**`CrashLoopBackOff` ไม่ใช่สาเหตุ** เป็นแค่ชื่อของช่วงรอก่อนลองใหม่ (10, 20, 40 วินาที ไปจนถึง 5 นาที) แก้แล้วไม่อยากรอก็ลบ Pod ทิ้ง

### เลขตอนจบ

| Exit code | มักแปลว่า |
|---|---|
| 0 | จบปกติ Deployment ไม่ควรจบ ดูว่า command ถูกไหม |
| 1, 3 | แอปเจอ error อ่าน log |
| 126, 127 | รันไฟล์ไม่ได้ / ไม่พบคำสั่ง |
| 137 | ถูก SIGKILL: OOM หรือปิดไม่ทันเวลา |
| 143 | ได้ SIGTERM แล้วจบ มักเป็นการปิดปกติ |

## 3. อ่าน event ให้เป็น

```console
Warning  Unhealthy  20s (x2 over 20s)  Readiness probe failed: ... connect: connection refused
Warning  Unhealthy  2s (x9 over 18s)   Readiness probe failed: HTTP probe failed with statuscode: 404
```

- `(x9 over 18s)` เกิด 9 ครั้งใน 18 วินาที ล่าสุด 2 วินาทีก่อน **เรื่องนี้ยังเกิดอยู่**
- บรรทัดบนหยุดไปแล้ว เป็นแค่ตอนแอปกำลังเปิด
- ข้อความที่สองเปลี่ยนจาก refused เป็น 404 แอปเปิดสำเร็จแล้ว ปัญหาคือ path

event ถูกลบหลังราว 1 ชั่วโมง ตรวจช้าไปจะว่างเปล่า ระบบจริงจึงต้องส่ง event เก็บไว้ที่อื่น (บท 10)

## 4. เรียกทีละชั้น

Pod พร้อมแต่ผู้ใช้เข้าไม่ได้ เรียกจากในสุดออกมา ชั้นแรกที่พังคือคำตอบ

| เรียก | ข้าม | พังแปลว่า |
|---|---|---|
| `localhost:8080` ใน Pod | ทุกอย่าง | แอป |
| IP ของ Pod | Service | ฟังแค่ `127.0.0.1` หรือ NetworkPolicy |
| IP ของ Service | DNS | selector หรือ targetPort |
| `http://demo` | Gateway | DNS |
| ผ่าน Gateway | | Route หรือ hostname |

`kubectl port-forward deploy/demo 8080:8080` ต่อตรงเข้า Pod ใช้ได้แต่ Service ไม่ได้ แปลว่าแอปดี ปัญหาอยู่ที่ Service

## 5. เข้าไปดู container ที่ไม่มีเครื่องมือ

image ที่ดีมีแต่แอป ไม่มี `curl` หรือ `ps` **ephemeral container** เอาเครื่องมือเข้าไปนั่งข้าง ๆ โดยไม่ restart

```bash
kubectl debug <pod> -it --image=busybox:1.37 --target=demo
```

`--target` ทำให้เห็น process ของ container นั้น

```console
PID   USER     COMMAND
    1 10001    {gunicorn} /venv/bin/python /venv/bin/gunicorn --bind 0.0.0.0:8080 ...
   23 10001    ps
$ wget -qO- localhost:8080/healthz
{"status":"ok"}
```

Pod ที่บังคับไม่ให้เป็น root จะไม่ยอมเปิด busybox ซึ่งเป็น root เราเจอจริง

```console
Error: container has runAsNonRoot and image will run as root
```

คำสั่งเงียบไปเฉย ๆ เหตุผลอยู่ใน `describe pod` ให้ระบุผู้ใช้เอง

```bash
echo '{"securityContext":{"runAsUser":10001}}' > user.json
kubectl debug <pod> -it --image=busybox:1.37 --target=demo --profile=restricted --custom=user.json
```

container ที่เพิ่มแล้วเอาออกไม่ได้จนกว่า Pod จะถูกลบ ใช้เสร็จควรลบ Pod ให้ Deployment สร้างใหม่

### ตรวจเครื่อง

```bash
kubectl debug node/lab-worker -it --image=busybox:1.37    # ไฟล์ของเครื่องอยู่ที่ /host
kubectl delete pod <ชื่อ node-debugger-...>                # ไม่ลบเอง
```

## 6. บางครั้งได้ บางครั้งไม่ได้

อาการยากที่สุด เพราะทุกอย่างขึ้นเขียว ให้คิดว่า **ชุดที่ควรเหมือนกันมีบางตัวไม่เหมือน**

```console
ผลการเปิดลิงก์ 10 ครั้ง: [404, 404, 404, 404, 302, 302, 302, 404, 404, 404]
```

1. เรียกแต่ละ Pod ตรง ๆ ตัวไหนต่างจากเพื่อน
2. เทียบ image, อายุ, เครื่อง: `kubectl get pods -o wide`
3. ลดเหลือตัวเดียวแล้วหายไหม ถ้าหาย แอปเก็บสถานะในตัวเอง
4. selector ไปกวาด Pod ของงานอื่นมาด้วยหรือเปล่า
5. พลาดเฉพาะตอน deploy → ตอน 8.4

## 7. ระหว่างเกิดเหตุ

- **ย้อนก่อน หาสาเหตุทีหลัง** ถ้าเพิ่ง deploy: `kubectl rollout undo`
- **เก็บหลักฐานก่อนลบ** `describe` และ `logs --previous` ลงไฟล์ ลบ Pod แล้วหายหมด
- แก้ด้วย `kubectl edit` ได้ในเหตุด่วน แต่ต้องกลับไปแก้ใน Git ไม่อย่างนั้น deploy ครั้งหน้าปัญหากลับมา
- เปลี่ยนทีละอย่าง แล้วดูผล

## 8. โจทย์ 12 ข้อ

อ่านจบไม่เท่ากับทำเป็น [`labs/k8s/drills`](../../labs/k8s/drills/README.md) มีโจทย์พร้อมตัวตรวจอัตโนมัติ

```bash
cd labs/k8s/drills
./drill.sh start 1
```

ทำจนแต่ละข้อไม่เกินเป้าเวลา แล้วเก็บไว้เล่าตอนสัมภาษณ์ คำถาม "Pod เปิดไม่ขึ้น ไล่อย่างไร" ตอบด้วยผัง 4 ข้อข้างบนได้เลย

## 9. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

โจทย์ทั้ง 12 ข้อพังก่อนแก้และผ่านหลังแก้ ทั้งในเครื่องและบน GitHub Actions `kubectl debug` ทั้งสองแบบรันจริง ตารางเลขตอนจบ 126, 127, 143 มาจากความหมายมาตรฐานของ Linux ไม่ได้สร้างกรณีในบทนี้

## แบบฝึก

1. ทำโจทย์ 1–11 ให้ครบ จดเวลาทุกข้อ
2. ทำข้อ 12 โดยไม่เปิดเฉลย เขียนว่าตัดอะไรออกไปบ้างตามลำดับ
3. เปิด debug container เข้า Redis แล้วดู process
4. **ทำให้พัง:** ให้เพื่อนเลือกสองข้อจาก 12 ข้อมารวมกันใน Deployment เดียว แล้วซ่อม
5. เขียน runbook หนึ่งหน้าของ `demo`: อาการ, คำสั่งที่ต้องรัน, ใครต้องรู้

## เช็กความเข้าใจ

1. `CrashLoopBackOff` แล้ว log ว่าง ดูอะไรต่อ
2. Deployment `0/3` และไม่มี Pod ดูที่ไหน
3. `Endpoints` มี IP แต่เรียกแล้ว `Connection refused` สงสัยอะไร
4. Pod `Pending` และ `Events: <none>` แปลว่าอะไร

<details><summary>เฉลย</summary>

1. `describe pod` ช่อง Last State ว่า `OOMKilled` ไหม และดู exit code
2. `describe replicaset` มักเป็น quota หรือ Pod Security
3. `targetPort` ไม่ตรงกับ port ที่แอปฟัง
4. scheduler ยังไม่เคยมอง Pod นี้เลย ตรวจ `kube-scheduler`
</details>

## อ่านต่อ

- [Troubleshooting applications](https://kubernetes.io/docs/tasks/debug/debug-application/)
- [Debug running pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/)

[← 8.9](9-packaging.md) · [ถัดไป: 8.11 ดูแล cluster →](11-operate.md)
