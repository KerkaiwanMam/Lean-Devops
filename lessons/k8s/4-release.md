# 8.4 อัปเดตโดยผู้ใช้ไม่รู้สึก: probe และการปิดอย่างนุ่มนวล

**จบตอนนี้ทำได้:** เปลี่ยนเวอร์ชันระหว่างมีคนใช้แล้วไม่มี request พลาดแม้แต่ครั้งเดียว และตั้ง probe โดยไม่ทำให้ระบบล่มเอง

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [8.3](3-network.md)

## 1. เริ่มจากวัด

ตอน 8.2 บอกว่า rolling update เปลี่ยนทีละตัว ฟังดูไม่น่ามีใครเห็น error มาวัดกัน [`load.sh`](../../labs/k8s/load.sh) เปิด Pod ที่ยิง `demo` จาก 8 thread เปิด connection ใหม่ทุกครั้ง แล้วนับผล

```bash
./load.sh 16 &
kubectl set image deployment/demo demo=demo:2
```

ผลของสามแบบ Pod 3 ตัวเท่ากัน

| ตั้งค่า | สำเร็จ | พลาด |
|---|---|---|
| A. ไม่มีอะไรเลย (`first.yaml`) | 7,072 | **184** |
| B. เพิ่ม readiness probe | 5,533 | **91** |
| C. เพิ่ม `preStop` ด้วย | 10,035 | **0** |

```console
# แบบ A
  3305  200 {"version":"1"}
  3767  200 {"version":"2"}
     2  FAIL [Errno 104] Connection reset by peer
   170  FAIL [Errno 111] Connection refused
    12  FAIL timed out
```

`kubectl rollout status` บอกว่าสำเร็จทั้งสามแบบ **"deploy สำเร็จ" ไม่ได้แปลว่าผู้ใช้ไม่เจอ error** ที่เหลือของตอนนี้อธิบายว่าสองบรรทัดที่เพิ่มแก้อะไร

## 2. ขาเข้า: readiness probe

Container เปิดแล้วไม่ได้แปลว่าแอปพร้อม Python ต้องโหลดโค้ดราวหนึ่งวินาที ช่วงนั้นไม่มีใครฟังที่ port ถ้าไม่บอกอะไร Kubernetes ถือว่าพร้อมทันทีที่ container เปิด แล้วส่งคนเข้าไปเจอประตูปิด

```yaml
readinessProbe:
  httpGet: { path: /healthz, port: http }
  periodSeconds: 2
```

kubelet ถามทุก 2 วินาที ตอบ 200–399 ถือว่าพร้อม จึงใส่เข้า Endpoints ไม่ผ่านก็ถอดออก **แต่ไม่ restart**

## 3. ขาออก: ทำไมยังพลาดอีก 91 ครั้ง

ตอนปิด Pod มีสองเรื่องเริ่ม **พร้อมกัน** ไม่ใช่ต่อกัน

```mermaid
sequenceDiagram
  participant API as API server
  participant K as kubelet
  participant App as แอปตัวเก่า
  participant P as kube-proxy ทุก node
  API->>K: ปิด Pod นี้
  API->>P: เอา Pod นี้ออกจาก Service
  K->>App: SIGTERM
  App->>App: หยุดรับงานใหม่ทันที
  Note over P: ยังแก้กฎไม่เสร็จ<br/>ส่งคนเข้ามาอยู่
  P--xApp: Connection refused
```

แอปปิดตัวเร็วกว่าที่ทุกเครื่องจะรู้ว่าต้องเลิกส่ง ยิ่ง cluster ใหญ่ช่องนี้ยิ่งกว้าง วิธีแก้ดูตลกแต่ถูกต้อง คือให้แอป **รออยู่เฉย ๆ ก่อนรับ SIGTERM**

```yaml
lifecycle:
  preStop:
    sleep: { seconds: 5 }
```

ช่วง 5 วินาทีนี้แอปยังรับงานตามปกติ ระหว่างที่ทุกเครื่องเลิกส่งงานใหม่มา แล้วจึงได้ SIGTERM และปิดโดยไม่มีใครรออยู่ ผลคือ 0

ราคาที่จ่าย: deploy ช้าลงตัวละ 5 วินาที คุ้มเกือบทุกครั้ง

### เวลาทั้งหมดต้องพอ

`terminationGracePeriodSeconds` (ค่าเริ่มต้น 30) คือเวลารวมของ `preStop` กับการปิดแอป หมดแล้วถูก SIGKILL ทันที ถ้าแอปมีงานที่ใช้เวลา 40 วินาที ต้องตั้งให้มากกว่านั้น

และแอปต้อง **รับ SIGTERM เป็น** ตอน 4.2 อธิบายแล้วว่า `CMD` แบบมีเครื่องหมาย `[ ]` ทำให้สัญญาณถึงแอปจริง ผิดข้อนี้ทุกการปิดจะรอจนครบ 30 วินาทีแล้วถูกฆ่า

## 4. liveness: ดาบสองคม

**liveness probe** ตอบว่า "โปรแกรมนี้ค้างจนต้องเปิดใหม่ไหม" ไม่ผ่านแล้ว **restart container**

| | readiness | liveness | startup |
|---|---|---|---|
| ไม่ผ่านแล้ว | เลิกส่งงาน | restart | restart |
| ถามเมื่อไร | ตลอดชีวิต | ตลอดชีวิต | ตอนเปิดเท่านั้น |
| คำถาม | รับงานได้ไหม | ค้างไหม | เปิดเสร็จหรือยัง |

### อย่าให้ liveness ตรวจของนอกแอป

[`liveness-bad.yaml`](../../labs/k8s/examples/liveness-bad.yaml) ให้ liveness ลองต่อ Redis ฟังดูรอบคอบ เราลบ Redis แล้วจับเวลา

```console
ก่อนลบ Redis   1/1   Running            0
+9s            1/1   Running            1
+18s           1/1   Running            2
+27s           0/1   CrashLoopBackOff   2
+45s           1/1   Running            3
```

แอปตัวนี้ไม่ได้ใช้ Redis ด้วยซ้ำ แต่ถูกฆ่าซ้ำเพราะ *เพื่อน* ป่วย ในระบบจริงทุก Pod จะโดนพร้อมกัน database สะดุด 10 วินาทีกลายเป็นแอปล่มทั้งระบบ และพอ Redis กลับมา แอปยังติดอยู่ใน `CrashLoopBackOff` ที่รอนานขึ้นเรื่อย ๆ

เอกสารทางการเตือนเรื่องนี้ว่าอาจทำให้[ล้มต่อกันเป็นทอด](https://kubernetes.io/docs/concepts/workloads/pods/probes/#liveness-probe) กฎที่ใช้ได้

- liveness ตรวจเฉพาะตัวแอป ง่ายที่สุดเท่าที่ทำได้ และทนกว่า readiness (เช่น 10 วินาที × 3 ครั้ง)
- **ไม่แน่ใจก็ไม่ต้องใส่** โปรแกรมที่ตายเองถูกเปิดใหม่อยู่แล้วโดยไม่ต้องมี liveness
- ไม่ต้องให้ readiness ตรวจ database ด้วย ถ้าทุกตัวไม่พร้อมพร้อมกัน ผู้ใช้เจอ `Connection refused` แทนที่จะได้หน้าบอกว่ามีปัญหา

## 5. แอปที่เปิดช้า: startup probe

แอปใช้เวลาเปิด 20 วินาที liveness ถามทุก 5 วินาที ไม่ผ่าน 2 ครั้งฆ่า ([`slow-start.yaml`](../../labs/k8s/examples/slow-start.yaml))

```console
NAME           READY   STATUS    RESTARTS     AGE
no-startup     1/1     Running   3 (5s ago)   37s
with-startup   1/1     Running   0            37s
```

ตัวแรกถูกฆ่าก่อนเปิดเสร็จทุกครั้ง **มันจะไม่มีวันเปิดสำเร็จ** แต่สถานะยังเป็น `Running` ให้ดูที่ `RESTARTS`

ตัวที่สองมี startup probe ซึ่งพักอีกสองตัวไว้จนกว่าจะเปิดเสร็จ

```yaml
startupProbe:
  httpGet: { path: /healthz, port: 8080 }
  periodSeconds: 3
  failureThreshold: 20     # ให้เวลาไม่เกิน 60 วินาที
```

ดีกว่า `initialDelaySeconds` ซึ่งเป็นการเดาเลขตายตัว เปิดเร็วก็ต้องรอ เปิดช้ากว่าก็ถูกฆ่า

## 6. อ่านอาการจาก event

```console
$ kubectl describe pod no-startup
Warning  Unhealthy  Liveness probe failed: ... dial tcp 10.244.2.27:8080: connect: connection refused
Normal   Killing    Container demo failed liveness probe, will be restarted
```

| ข้อความ | แปลว่า |
|---|---|
| `connection refused` | ยังไม่มีใครฟัง แอปยังเปิดไม่เสร็จ หรือ port ผิด |
| `statuscode: 404` | แอปเปิดแล้ว แต่ path ของ probe ผิด |
| `statuscode: 500` | แอปบอกเองว่าไม่พร้อม |
| `context deadline exceeded`, `timed out` | ตอบช้ากว่า `timeoutSeconds` (ค่าเริ่มต้น 1 วินาที) |

บรรทัด `Unhealthy` หนึ่งหรือสองครั้งตอนเปิดเป็นเรื่องปกติ

## 7. ชุดที่ใช้กับแอปเว็บทั่วไป

อยู่ใน [`kustomize/base/demo.yaml`](../../labs/k8s/kustomize/base/demo.yaml) ครบ

- [ ] `replicas` อย่างน้อย 2
- [ ] readiness probe
- [ ] `preStop` 5 วินาที
- [ ] `maxUnavailable: 0`
- [ ] แอปปิดตัวเองเมื่อได้ SIGTERM
- [ ] liveness ที่ไม่แตะของภายนอก หรือไม่มี
- [ ] วัดจริงด้วยการยิงระหว่าง deploy

## 8. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ตัวเลขทั้งหมดวัดจริงบน kind ตัวเลขที่พลาดจะต่างไปตามเครื่อง แบบ C รันซ้ำบน GitHub Actions แล้วได้ 20,354 สำเร็จ 0 พลาด ยังไม่ได้วัดผ่าน load balancer ของ cloud ซึ่งอัปเดตช้ากว่า อาจต้องรอนานกว่า 5 วินาที

## แบบฝึก

1. วัดแบบ A, B, C เองแล้วจดตัวเลข
2. ลด `preStop` เป็น 1 วินาที แล้วหาค่าต่ำสุดที่ยังได้ 0 ในเครื่องคุณ
3. ปล่อย `demo:9` ระหว่างยิง ผู้ใช้เห็นอะไร
4. ใช้ `kubectl rollout restart` ระหว่างยิง ต้องได้ 0 เช่นกัน
5. **ทำให้พัง:** ตั้ง `terminationGracePeriodSeconds: 2` คู่กับ `preStop` 5 วินาที แล้ววัด
6. **โจทย์ซ่อม:** ทุกครั้งที่ database สำรองข้อมูลตอนตีสาม แอปทั้ง 10 ตัว restart พร้อมกัน เปิดดูอะไรก่อน

<details><summary>แนวตอบข้อ 6</summary>

ดู `describe pod` ว่า event เป็น `failed liveness probe` ไหม แล้วดูว่า path นั้นไปแตะ database หรือเปล่า แก้ให้ liveness ตรวจแค่ตัวแอป
</details>

## เช็กความเข้าใจ

1. readiness กับ liveness ไม่ผ่าน ผลต่างกันอย่างไร
2. ทำไมแอปที่ปิดตัวเร็วกลับทำให้ผู้ใช้เจอ error
3. แอปใช้เวลาเปิด 60 วินาที ควรแก้ที่ probe ตัวไหน
4. ไม่ใส่ liveness เลย โปรแกรมที่ crash จะถูกเปิดใหม่ไหม

<details><summary>เฉลย</summary>

1. readiness ถอดออกจาก Service ส่วน liveness เปิด container ใหม่
2. เครื่องอื่นยังไม่รู้ว่าต้องเลิกส่งงานมา `preStop` ให้เวลาส่วนนี้
3. startup probe
4. ถูกเปิดใหม่ เพราะ process จบไปแล้ว liveness มีไว้จับกรณีที่ค้างแต่ไม่ตาย
</details>

## อ่านต่อ

- [Liveness, readiness และ startup probes](https://kubernetes.io/docs/concepts/workloads/pods/probes/)
- [Pod termination](https://kubernetes.io/docs/concepts/workloads/pods/pod-termination/)

[← 8.3](3-network.md) · [ถัดไป: 8.5 ConfigMap และ Secret →](5-config.md)
