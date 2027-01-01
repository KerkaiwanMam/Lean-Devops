# 8.8 ความปลอดภัย: RBAC, Pod Security และ NetworkPolicy

**จบตอนนี้ทำได้:** ให้สิทธิ์เท่าที่ต้องใช้ ตรวจได้ว่าใครทำอะไรได้ ทำให้ Pod ผ่านระดับ `restricted` และกั้น network ระหว่างแอป พร้อมพิสูจน์ว่ากั้นจริง

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [8.3](3-network.md), [8.5](5-config.md), [4.7](../docker/7-registry-security.md)

## 1. สามคำถาม

| คำถาม | เครื่องมือ |
|---|---|
| ใครสั่ง cluster ทำอะไรได้ | RBAC |
| Pod ทำอะไรกับเครื่องได้ | `securityContext`, Pod Security |
| Pod คุยกับใครได้ | NetworkPolicy |

ค่าเริ่มต้นของข้อสองและสามคือ **ได้ทุกอย่าง** Kubernetes ไม่ได้ปลอดภัยเองตั้งแต่ติดตั้ง

## 2. RBAC: ใครทำอะไรได้

สิทธิ์เกิดจากสามชิ้นต่อกัน

```mermaid
flowchart LR
  S[ใคร<br/>User, Group,<br/>ServiceAccount] --> B[RoleBinding<br/>ผูกเข้าด้วยกัน]
  B --> R[Role<br/>ทำอะไร กับของชนิดไหน]
```

| ขอบเขต | รายการสิทธิ์ | การผูก |
|---|---|---|
| namespace เดียว | `Role` | `RoleBinding` |
| ทั้ง cluster | `ClusterRole` | `ClusterRoleBinding` |

[`rbac.yaml`](../../labs/k8s/examples/rbac.yaml) สร้าง `viewer` ที่ดู Pod กับ log ได้อย่างเดียว

```yaml
kind: Role
rules:
  - apiGroups: [""]              # "" คือกลุ่มหลัก เช่น pods, services
    resources: [pods, pods/log]
    verbs: [get, list, watch]
```

**มีแต่การอนุญาต ไม่มีการห้าม** ถ้ามีสองบทบาท ได้สิทธิ์รวมของทั้งคู่ จะเอาสิทธิ์ออกต้องไปหาว่าใครให้มา

### ตรวจสิทธิ์โดยสวมบท

```console
$ kubectl auth can-i list pods --as=system:serviceaccount:shop:viewer
yes
$ kubectl auth can-i get secrets --as=system:serviceaccount:shop:viewer
no
$ kubectl delete pod redis-0 --as=system:serviceaccount:shop:viewer
Error from server (Forbidden): pods "redis-0" is forbidden: User "system:serviceaccount:shop:viewer"
cannot delete resource "pods" in API group "" in the namespace "shop"
```

ข้อความ `Forbidden` บอกครบว่า *ใคร ทำอะไร กับอะไร ที่ไหน* คัดลอกสี่อย่างนี้ไปเขียน Role ได้ตรง ๆ

### สิทธิ์ที่อันตรายกว่าที่เห็น

| สิทธิ์ | ทำไม |
|---|---|
| สร้าง Pod | อ่านทุก Secret ใน namespace ได้ (ตอน 8.5) และใช้สิทธิ์ของ ServiceAccount ใดก็ได้ในนั้น |
| `pods/exec` | เข้าไปใน Pod ใดก็ได้ |
| `list secrets` | ได้ค่ามาทั้งหมด ไม่ใช่แค่ชื่อ |
| `*` | รวมของที่จะเพิ่มในอนาคตด้วย |
| `cluster-admin` | ทุกอย่าง **ไม่ควรให้ pipeline ใช้** |

## 3. ServiceAccount: ตัวตนของ Pod

ทุก Pod ได้บัตรประจำตัวใส่ไว้ในไฟล์โดยอัตโนมัติ

```console
$ kubectl exec config-demo -- ls /var/run/secrets/kubernetes.io/serviceaccount
ca.crt
namespace
token
```

ใครเจาะแอปได้ก็ได้บัตรนี้ไปคุยกับ API server **แอปส่วนใหญ่ไม่เคยใช้ ปิดไปเลย**

```yaml
spec:
  automountServiceAccountToken: false
```

แอปที่ต้องใช้จริงให้มี ServiceAccount ของตัวเอง อย่าเพิ่มสิทธิ์ให้ตัวชื่อ `default` เพราะทุก Pod ที่ไม่ได้ระบุจะได้ไปด้วย

## 4. Pod Security: ห้าม Pod ที่อันตราย

ติดป้ายให้ namespace แล้ว API server จะปฏิเสธ Pod ที่ไม่ผ่าน

```bash
kubectl label namespace shop pod-security.kubernetes.io/enforce=restricted
```

| ระดับ | กันอะไร |
|---|---|
| `privileged` | ไม่กัน (ค่าเริ่มต้น) |
| `baseline` | ของที่หลุดไปถึงเครื่องได้ชัด ๆ เช่น `privileged: true`, `hostPath` |
| `restricted` | แบบเข้ม ต้องไม่เป็น root และทิ้งสิทธิ์พิเศษทั้งหมด **ใช้กับแอปทั่วไป** |

```console
$ kubectl run bad --image=demo:1
Error from server (Forbidden): pods "bad" is forbidden: violates PodSecurity "restricted:latest":
  allowPrivilegeEscalation != false (...), unrestricted capabilities (...),
  runAsNonRoot != true (...), seccompProfile (...)
```

ข้อความบอกสี่อย่างที่ขาด ใส่ตามนั้น

```yaml
spec:
  securityContext:
    runAsNonRoot: true
    seccompProfile: { type: RuntimeDefault }
  containers:
    - name: demo
      securityContext:
        allowPrivilegeEscalation: false
        readOnlyRootFilesystem: true      # ไม่บังคับ แต่ควรมี
        capabilities: { drop: ["ALL"] }
```

```console
$ kubectl exec deploy/demo -- sh -c 'echo x > /app/x; id; grep CapEff /proc/1/status'
sh: 1: cannot create /app/x: Read-only file system
uid=10001 gid=0(root) groups=0(root)
CapEff: 0000000000000000
```

### กับดัก: Deployment สำเร็จแต่ไม่มี Pod

Pod Security ตรวจที่ *Pod* ไม่ใช่ Deployment

```console
$ kubectl create deployment bad --image=busybox:1.37
Warning: would violate PodSecurity "restricted:latest": ...
deployment.apps/bad created
$ kubectl get deployment bad
NAME   READY   UP-TO-DATE   AVAILABLE
bad    0/1     0            0
$ kubectl get pods -l app=bad
No resources found
```

`created` และไม่มี Pod ให้ `describe` เหตุผลอยู่ที่ ReplicaSet: `kubectl describe replicaset -l app=bad` ใน pipeline บรรทัด Warning มักไม่มีใครอ่าน

ระบบที่มีของเดิมอยู่ ให้เริ่มจาก `warn=restricted` กับ `audit=restricted` ดูว่าอะไรจะพัง แล้วค่อยเปลี่ยนเป็น `enforce`

## 5. NetworkPolicy: ใครคุยกับใครได้

ค่าเริ่มต้นทุก Pod คุยกันได้ข้าม namespace จาก Pod ในห้องอื่น

```console
$ redis-cli -h redis.shop ping
PONG
```

แอปไหนถูกเจาะก็ไปถึง Redis ของเราได้ กฎมาตรฐานคือ **ปิดทั้งหมดก่อน แล้วเปิดเท่าที่ใช้** ([`networkpolicy.yaml`](../../labs/k8s/examples/networkpolicy.yaml))

```yaml
kind: NetworkPolicy
metadata: { name: default-deny-ingress }
spec:
  podSelector: {}            # ทุก Pod ใน namespace นี้
  policyTypes: [Ingress]     # ขาเข้า ไม่มี rule = ไม่ให้ใครเข้า
---
kind: NetworkPolicy
metadata: { name: redis-from-demo }
spec:
  podSelector:
    matchLabels: { app: redis }
  ingress:
    - from:
        - podSelector:
            matchExpressions: [{ key: app, operator: In, values: [demo, demo-canary] }]
      ports: [{ port: 6379 }]
```

ผลบน GitHub Actions

```console
ก่อน: PONG
หลัง: blocked
demo -> redis: True
```

### ประกาศได้ ไม่ได้แปลว่าบังคับใช้

ไฟล์เดียวกันบนเครื่องทดสอบอีกเครื่องของเรา

```console
networkpolicy.networking.k8s.io/default-deny-ingress created
$ redis-cli -h redis.shop ping
PONG
```

`created` ไม่มี error ไม่มี warning และ **ไม่กันอะไรเลย** คนบังคับใช้คือ network plugin ไม่ใช่ Kubernetes เอง plugin บางตัวไม่รองรับ ของเรารองรับแต่ kernel ของเครื่องนั้นขาดส่วนที่ต้องใช้ จึงเห็นแค่ error ใน log ของ plugin

**ทุกครั้งที่ตั้ง NetworkPolicy ต้องลองเรียกจากที่ที่ควรถูกกั้น** ไม่ทดสอบก็ไม่รู้ว่ามีหรือไม่มี

### เรื่องจริง: policy ของเรากั้นงานของเราเอง

หลังเปิด policy ข้างบน เราเพิ่ม canary (ตอน 8.3) ใน CI แล้วล้ม เรียกได้ 9 ครั้งแล้วเจอ error Pod `demo-canary` พร้อม Service ถูก Route ถูก แต่ policy รุ่นแรกอนุญาตแค่ `app: demo` **canary ใช้ label ใหม่ จึงถูกกั้นทั้งขาเข้าและขาไป Redis**

บนเครื่องที่ไม่บังคับใช้ policy ทุกอย่างผ่าน จึงเห็นใน CI เท่านั้น บทเรียนสองข้อ: เพิ่ม Pod ชนิดใหม่ต้องดู policy ด้วย และเครื่องทดสอบที่ผ่อนกว่า production จะซ่อนปัญหา

### ขาออก

เพิ่ม `Egress` เพื่อกันแอปที่ถูกเจาะส่งข้อมูลออก **ต้องเปิด DNS (port 53 ทั้ง UDP และ TCP) ด้วยเสมอ** ไม่อย่างนั้นทุกอย่างพังด้วยข้อความ `bad address` ซึ่งดูเหมือนปัญหา DNS

## 6. อย่างอื่นที่ควรรู้

- **image:** สแกน เซ็น และระบุ digest (ตอน 4.7, 5.7) ให้ cluster รับเฉพาะ image จาก registry ของเราได้ด้วย admission policy (บท 11)
- **kubeconfig คือกุญแจ** ห้าม commit ห้ามแปะในแชต
- **API server ไม่ควรเปิดสู่อินเทอร์เน็ตทั้งหมด** จำกัด IP หรือใช้ VPN
- **audit log** เปิดไว้ตั้งแต่แรก ตอนเกิดเรื่องจะเปิดย้อนหลังไม่ได้
- **อัปเดต** Kubernetes แต่ละรุ่นได้ patch ราว 1 ปี (ตอน 8.11)

## 7. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

RBAC, Pod Security และ NetworkPolicy ขาเข้ารันจริง ผลการกั้นมาจาก GitHub Actions ส่วนตัวอย่างที่กั้นไม่ได้มาจากเครื่องทดสอบที่ kernel ไม่รองรับ ยังไม่ได้ลอง: Egress, audit log, admission policy

## แบบฝึก

1. สร้าง `deployer` ที่แก้ Deployment ใน `shop` ได้อย่างเดียว ทดสอบทั้งสิ่งที่ควรได้และไม่ควรได้
2. ติดป้าย `restricted` ให้ namespace ที่มี `first.yaml` แล้วแก้จนผ่าน
3. เปิด NetworkPolicy แล้วพิสูจน์จาก namespace อื่นว่า Redis ถูกกั้น
4. เพิ่ม Egress ให้ `demo` ไปได้แค่ Redis กับ DNS
5. **ทำให้พัง:** ทำข้อ 4 โดยไม่เปิด DNS แล้วจำข้อความ error ไว้
6. **โจทย์ซ่อม:** pipeline ใช้ ServiceAccount ที่ `can-i create deployments` ตอบ yes แต่ `helm upgrade` ได้ `Forbidden` เรื่อง secrets

<details><summary>แนวตอบข้อ 6</summary>

Helm เก็บประวัติเป็น Secret ใน namespace (ตอน 8.9) จึงต้องมีสิทธิ์อ่านและเขียน Secret ใน namespace นั้นด้วย ผลคือ pipeline อ่าน Secret ทุกตัวในนั้นได้ จึงควรแยก namespace ตามแอป
</details>

## เช็กความเข้าใจ

1. อยากห้ามคนหนึ่งลบ Pod เขียน Role อย่างไร
2. `deployment created` แต่ไม่มี Pod ดูที่ไหน
3. จะรู้ได้อย่างไรว่า NetworkPolicy ทำงาน
4. ทำไม `automountServiceAccountToken: false` จึงควรเป็นค่าปกติ

<details><summary>เฉลย</summary>

1. ไม่มีการห้าม ต้องหา Role ที่ให้สิทธิ์ลบแล้วเอาออก
2. `describe replicaset`
3. ลองเรียกจาก Pod ที่ควรถูกกั้น แล้วต้องไม่สำเร็จ
4. แอปส่วนใหญ่ไม่ใช้ และคนที่เจาะแอปได้จะใช้บัตรนั้นคุยกับ API server ได้
</details>

## อ่านต่อ

- [RBAC good practices](https://kubernetes.io/docs/concepts/security/rbac-good-practices/)
- [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/) · [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)

[← 8.7](7-scheduling.md) · [ถัดไป: 8.9 Kustomize และ Helm →](9-packaging.md)
