# 8.5 ConfigMap และ Secret

**จบตอนนี้ทำได้:** แยก config ออกจาก image ส่งเข้าแอปสองทางและรู้ว่าต่างกันอย่างไร และรู้ว่า Secret ปลอดภัยแค่ไหนจริง ๆ

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [8.2](2-workloads.md)

## 1. ทำไมต้องแยก

image ตัวเดียวควรใช้ได้ทั้ง dev และ production (ตอน 5.5) สิ่งที่ต่างกันต้องมาจากข้างนอก Kubernetes มีสอง object

| | ConfigMap | Secret |
|---|---|---|
| เก็บ | ค่าทั่วไป | รหัสผ่าน, token, ใบรับรอง |
| ขนาดสูงสุด | 1 MiB | 1 MiB |
| ต่างกันจริง ๆ ที่ | | คุมสิทธิ์แยกได้, ไม่แสดงค่าใน `describe`, บน node อยู่ใน memory |

ต่างกันน้อยกว่าที่ชื่อบอก หัวข้อ 4 พิสูจน์ให้ดู

## 2. ส่งเข้าแอปได้สองทาง

[`config.yaml`](../../labs/k8s/examples/config.yaml) ส่งค่าเดียวกันทั้งสองทาง

```yaml
env:
  - name: GREETING                 # ทางที่ 1: environment
    valueFrom:
      configMapKeyRef: { name: app-config, key: GREETING }
volumeMounts:
  - { name: config, mountPath: /etc/app }   # ทางที่ 2: ไฟล์
volumes:
  - name: config
    configMap: { name: app-config }
```

```console
$ kubectl exec config-demo -- sh -c 'echo $GREETING; cat /etc/app/app.conf'
สวัสดี
color=blue
```

แต่ละ key กลายเป็นหนึ่งไฟล์ ถ้าอยากใส่ทุก key เป็น environment ในครั้งเดียวใช้ `envFrom`

## 3. แก้ ConfigMap แล้วทำไมแอปไม่เปลี่ยน

คำถามที่ทุกคนเจอ แก้ค่าแล้วรอดู

```console
$ kubectl patch configmap app-config -p '{"data":{"GREETING":"hello","app.conf":"color=red\n"}}'

# 21 วินาทีต่อมา
env: สวัสดี
file: สวัสดี color=blue

# ผ่านไปหนึ่งนาที
env: สวัสดี
file: hello color=red
```

- **environment ไม่เปลี่ยนเลย** ค่าถูกใส่ตอนเปิด process เปลี่ยนทีหลังไม่ได้ ต้องเปิด Pod ใหม่
- **ไฟล์เปลี่ยนเอง แต่ช้า** kubelet ตรวจเป็นรอบ เราจับเวลาได้ 59 วินาที ([เอกสาร](https://kubernetes.io/docs/concepts/configuration/configmap/#mounted-configmaps-are-updated-automatically)) และแอปต้องอ่านไฟล์ใหม่เอง
- **mount แบบ `subPath` ไม่เปลี่ยนเลย** เหมือน environment ไฟล์ของเรายังเป็น `color=blue` หลังผ่านไปหนึ่งนาที

### วิธีที่ใช้จริง: ชื่อใหม่ทุกครั้งที่ค่าเปลี่ยน

พึ่งการอัปเดตเงียบ ๆ มีปัญหาตรงที่แต่ละ Pod เปลี่ยนไม่พร้อมกัน และถ้าค่าผิดจะพังทุกตัวโดยไม่มี rollout ให้หยุด ทางที่ดีกว่าคือให้ config ใหม่มีชื่อใหม่ Deployment จึงเปลี่ยน แล้วเกิด rolling update ตามปกติ Kustomize ทำให้เอง (ตอน 8.9)

```console
configmap/demo-config-tm2m2t97d5     ← ค่าเดิม
configmap/demo-config-dt26k6fh28     ← แก้ค่า ได้ชื่อใหม่
```

ค่าใหม่ผิด Pod ใหม่ไม่ผ่าน readiness ตัวเก่ายังอยู่พร้อม config เก่า และ `rollout undo` ย้อนกลับได้ทั้งคู่

ถ้าไม่ได้ใช้ Kustomize ให้ `kubectl rollout restart` หลังแก้ทุกครั้ง

## 4. Secret เป็นความลับแค่ไหน

```console
$ kubectl get secret app-secret -o yaml
data:
  API_KEY: bm90LWEtcmVhbC1rZXktMTIz

$ echo bm90LWEtcmVhbC1rZXktMTIz | base64 -d
not-a-real-key-123
```

**base64 ไม่ใช่การเข้ารหัส** เป็นการเขียนอีกแบบเพื่อเก็บข้อมูลที่ไม่ใช่ตัวหนังสือได้ ไม่มีกุญแจ ใครก็แปลงกลับได้

แล้วในฐานข้อมูลล่ะ เราอ่าน etcd ตรง ๆ

```console
$ etcdctl get /registry/secrets/b/app-secret
...API_KEY..not-a-real-key-123..Opaque...
```

**อ่านได้ทั้งดุ้น** ค่าเริ่มต้นของ Kubernetes ไม่เข้ารหัส Secret ใน etcd ใครได้ไฟล์สำรองของ etcd ไป ได้ความลับทุกตัว ต้องเปิด [encryption at rest](https://kubernetes.io/docs/tasks/administer-cluster/encrypt-data/) เอง

ความลับรั่วได้สี่ทาง

| ทาง | ป้องกัน |
|---|---|
| อ่าน Secret ผ่าน API | ให้สิทธิ์เฉพาะคนที่ต้องใช้ (ตอน 8.8) |
| **คนที่สร้าง Pod ได้** สั่งให้ Pod ใช้ Secret แล้วพิมพ์ออกมา | คนที่สร้าง Pod ใน namespace ได้ เท่ากับอ่านทุก Secret ในนั้นได้ จึงแยก namespace |
| ไฟล์สำรองของ etcd | encryption at rest |
| ไฟล์ YAML ใน Git | ห้าม commit Secret **base64 แล้วก็ห้าม** |

### แล้วเก็บ Secret ไว้ที่ไหนถ้าไม่ใช่ Git

| วิธี | ทำงานอย่างไร | เหมาะกับ |
|---|---|---|
| [External Secrets](https://external-secrets.io/) | ใน Git มีแค่ชื่อ ของจริงดึงจาก AWS Secrets Manager หรือ Vault | ใช้ cloud อยู่แล้ว |
| [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets) | เข้ารหัสด้วยกุญแจของ cluster จึง commit ได้ | ทีมเล็ก |
| สร้างด้วยมือ | `kubectl create secret` | ฝึก |

```bash
# อ่านจากไฟล์ ไม่ให้ค่าไปอยู่ในประวัติคำสั่ง
kubectl create secret generic app-secret --from-file=API_KEY=./key.txt
```

### environment หรือไฟล์ดีกว่า

สำหรับความลับ **ไฟล์ดีกว่า** environment ติดไปกับ process ลูก และมักถูกพิมพ์ใน log ตอนแอปพัง ไฟล์ตั้งสิทธิ์ได้ เปลี่ยนค่าได้โดยไม่เปิดใหม่ และอยู่ใน memory ของ node ไม่ถูกเขียนลง disk

```yaml
volumes:
  - name: secret
    secret: { secretName: app-secret, defaultMode: 0400 }
```

ถ้าแอปไม่ได้รันเป็น root ต้องตั้ง `fsGroup` ให้อ่านไฟล์ได้ด้วย และใช้ `0440`

## 5. ตั้งชื่อผิดแล้วเกิดอะไร

```console
NAME                    READY   STATUS                       RESTARTS
demo-6d4ff9595c-fxg9p   0/1     CreateContainerConfigError   0

$ kubectl describe pod demo-6d4ff9595c-fxg9p
Warning  Failed  Error: couldn't find key GREETINGS in ConfigMap drill-2/demo-config
```

container ยังไม่เคยเปิด จึงไม่มี log ให้ดู ข้อความอยู่ใน `describe` เท่านั้น ถ้าเป็นค่าที่ขาดได้ ใส่ `optional: true`

ถ้าอ้างเป็น *volume* แล้วไม่มี ConfigMap จะค้างที่ `ContainerCreating` แทน พร้อม event `FailedMount ... configmap "nope" not found`

## 6. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ผลลัพธ์ทั้งหมดรันจริง รวมการอ่านค่าจาก etcd ยังไม่ได้ลอง: encryption at rest, External Secrets และ Sealed Secrets

## แบบฝึก

1. ย้าย `REDIS_URL` ของ `demo` ไปไว้ใน ConfigMap แล้วใช้ `envFrom`
2. แก้ค่า แล้วจับเวลาว่าไฟล์ใน Pod เปลี่ยนเมื่อไร
3. ทำให้ `demo` ใช้ค่าใหม่โดยผู้ใช้ไม่เจอ error
4. สร้าง Secret จากไฟล์ แล้วตรวจว่าค่าไม่อยู่ใน `history` ของ shell
5. **ทำให้พัง:** เขียน Pod ที่พิมพ์ทุก Secret ใน namespace ออก log โดยคุณมีแค่สิทธิ์สร้าง Pod
6. **โจทย์ซ่อม:** เปลี่ยนรหัส database ใน Secret แล้ว Pod บางตัวต่อได้ บางตัวไม่ได้

<details><summary>แนวตอบข้อ 6</summary>

ตัวที่ต่อไม่ได้เปิดก่อนเปลี่ยนรหัสและรับค่าเป็น environment ตัวที่เปิดทีหลังได้ค่าใหม่ ใช้ `rollout restart` และครั้งหน้าให้ database รับรหัสทั้งเก่าและใหม่ช่วงเปลี่ยน
</details>

## เช็กความเข้าใจ

1. แก้ ConfigMap แล้วแอปที่อ่านจาก environment เห็นค่าใหม่เมื่อไร
2. base64 ป้องกันอะไร
3. เพื่อนมีสิทธิ์สร้าง Pod แต่ไม่มีสิทธิ์อ่าน Secret อ่าน Secret ได้ไหม
4. `CreateContainerConfigError` ดู log ได้ไหม

<details><summary>เฉลย</summary>

1. เมื่อ Pod ถูกสร้างใหม่เท่านั้น
2. ไม่ป้องกันอะไร เป็นแค่รูปแบบการเขียน
3. ได้ สั่งให้ Pod ใช้ Secret แล้วพิมพ์ออกมา
4. ไม่ได้ container ยังไม่เปิด ต้องดู `describe`
</details>

## อ่านต่อ

- [ConfigMap](https://kubernetes.io/docs/concepts/configuration/configmap/) · [Secret](https://kubernetes.io/docs/concepts/configuration/secret/)
- [Good practices for Secrets](https://kubernetes.io/docs/concepts/security/secrets-good-practices/)

[← 8.4](4-release.md) · [ถัดไป: 8.6 ข้อมูลและงานแบบอื่น →](6-storage-jobs.md)
