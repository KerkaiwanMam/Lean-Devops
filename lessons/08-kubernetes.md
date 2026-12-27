# บทที่ 8: Kubernetes

**เป้าหมาย:** รันแอปบน cluster ให้ update ได้โดยผู้ใช้ไม่รู้สึก และไล่ปัญหาได้เป็นระบบ

ผลสำรวจ CNCF ปี 2025 พบว่า 82% ของผู้ใช้ container รัน Kubernetes ใน production เพิ่มจาก 66% ในปี 2023 ([CNCF](https://www.cncf.io/announcements/2026/01/20/kubernetes-established-as-the-de-facto-operating-system-for-ai-as-production-use-hits-82-in-2025-cncf-annual-cloud-native-survey/)) ตัวเลขนี้นับเฉพาะองค์กรที่ใช้ container อยู่แล้ว จึงไม่ได้แปลว่าทุกบริษัทต้องใช้ แอปไม่กี่ตัวมักง่ายกว่าถ้าใช้ ECS หรือ Compose

## 8.1 แนวคิดเดียวที่ต้องเข้าใจก่อน

เราประกาศ **desired state** แล้ว controller คอยเทียบกับของจริงและแก้ให้ตรงกันไม่หยุด เช่น บอกว่าต้องมี 2 Pod ลบไปหนึ่ง ระบบจะสร้างใหม่เอง

**ส่วนประกอบ**

- Control plane: `kube-apiserver` ทางเข้าเดียวของทุกคำสั่ง, `etcd` เก็บสถานะ, `scheduler` เลือก node, `controller-manager` ปรับให้ตรง
- Node: `kubelet` ดูแล Pod, container runtime, และ network plugin (CNI)

## 8.2 Object หลัก

| Object | หน้าที่ |
|---|---|
| Pod | หน่วยเล็กสุด ตายแล้วไม่ฟื้น จึงไม่สร้างตรง ๆ |
| Deployment | ดูแลจำนวน Pod, rolling update, rollback |
| Service | ชื่อและ IP คงที่ หน้า Pod ที่เปลี่ยนตลอด |
| ConfigMap / Secret | config และค่าลับ |
| StatefulSet, PVC | งานที่ต้องเก็บข้อมูล |
| Job / CronJob | งานที่ทำแล้วจบ หรือทำตามเวลา |
| Gateway / HTTPRoute | รับ traffic จากภายนอก |

**เรียน Gateway API ไม่ใช่ ingress-nginx** โครงการ Ingress NGINX ประกาศยุติ โดยดูแลถึงมีนาคม 2026 หลังจากนั้นไม่มี security patch และแนะนำให้ย้ายไป Gateway API ([Kubernetes](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/)) ตัว Ingress API ยังอยู่ แต่หยุดเพิ่มความสามารถแล้ว ([Google Open Source](https://opensource.googleblog.com/2026/02/the-end-of-an-era-transitioning-away-from-ingress-nginx.html)) จึงยังควรอ่าน Ingress ออก เพราะระบบเดิมใช้อยู่มาก

## 8.3 Manifest ที่พร้อมใช้งาน

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: demo
spec:
  replicas: 2
  selector:
    matchLabels: { app: demo }
  template:
    metadata:
      labels: { app: demo }
    spec:
      automountServiceAccountToken: false
      securityContext:
        runAsNonRoot: true
        seccompProfile: { type: RuntimeDefault }
      containers:
        - name: demo
          image: demo:1
          ports:
            - containerPort: 8080
          resources:
            requests: { cpu: 50m, memory: 128Mi }
            limits: { memory: 128Mi }
          readinessProbe:
            httpGet: { path: /healthz, port: 8080 }
            periodSeconds: 5
          livenessProbe:
            httpGet: { path: /healthz, port: 8080 }
            periodSeconds: 10
            failureThreshold: 3
          securityContext:
            allowPrivilegeEscalation: false
            capabilities: { drop: ["ALL"] }
---
apiVersion: v1
kind: Service
metadata:
  name: demo
spec:
  selector: { app: demo }
  ports:
    - port: 80
      targetPort: 8080
```

**Probe** ([Kubernetes](https://kubernetes.io/docs/concepts/workloads/pods/probes/))

- **readiness** ไม่ผ่าน → หยุดส่ง traffic แต่ไม่ restart
- **liveness** ไม่ผ่าน → restart container **อย่าให้ liveness ตรวจ database** ถ้า database ล่ม ทุก Pod จะ restart วนไป
- **startup** ใช้กับแอปที่เปิดช้า probe อื่นจะเริ่มหลังตัวนี้ผ่าน

**Resources**

- `requests` ใช้ตัดสินว่าจะวางที่ node ไหน ส่วน `limits` คือเพดาน
- memory เกิน limit → ถูก kill (`OOMKilled`) ส่วน CPU เกิน → ถูกหน่วงให้ช้าลง

## 8.4 ความปลอดภัยของ cluster

- Secret **ไม่ถูกเข้ารหัสใน etcd โดยปริยาย** base64 ไม่ใช่การเข้ารหัส ต้องเปิด encryption at rest ([Kubernetes](https://kubernetes.io/docs/concepts/security/secrets-good-practices/))
- RBAC: ใช้ RoleBinding ใน namespace ก่อน ClusterRoleBinding และเลี่ยง wildcard คนที่สร้าง Pod ได้ จะอ่าน Secret ใน namespace นั้นได้โดยอ้อม ([RBAC](https://kubernetes.io/docs/concepts/security/rbac-good-practices/))
- NetworkPolicy: เริ่มจาก deny ทั้งหมดแล้วเปิดเท่าที่ใช้ CNI ต้องรองรับด้วย
- ใช้ Pod Security Standards ระดับ `restricted` กับแอปทั่วไป

## 8.5 ลำดับการไล่ปัญหา

หัวข้อนี้หนักที่สุดในข้อสอบ CKA (30%)

```bash
kubectl get pods -o wide
kubectl describe pod <pod>
kubectl logs <pod> --previous
kubectl get events --sort-by=.lastTimestamp
kubectl get endpointslices -l kubernetes.io/service-name=demo
kubectl debug -it <pod> --image=busybox --target=demo
```

| สถานะ | ตรวจอะไร |
|---|---|
| `Pending` | ทรัพยากรไม่พอ, taint, PVC ยังไม่ผูก |
| `ImagePullBackOff` | ชื่อหรือ tag ผิด, ไม่มีสิทธิ์ดึง |
| `CrashLoopBackOff` | `logs --previous`, config ขาด, liveness เข้มเกินไป |
| `Running` แต่เข้าไม่ได้ | EndpointSlice ว่าง แปลว่า label ไม่ตรงหรือ readiness ไม่ผ่าน |

## 8.6 จัดการ manifest หลาย environment

- **Kustomize** มีใน `kubectl` แก้ทับเฉพาะส่วนที่ต่าง เหมาะกับแอปของเราเอง
- **Helm** เป็น package มี template เหมาะกับการติดตั้งของคนอื่น

## Lab

ใช้ [kind](https://kind.sigs.k8s.io/docs/user/quick-start/) รัน cluster ในเครื่อง ไม่มีค่าใช้จ่าย

1. ทำ [Learn Kubernetes Basics](https://kubernetes.io/docs/tutorials/kubernetes-basics/) ให้ครบ 6 ส่วน
2. โหลด image เข้า cluster ด้วย `kind load docker-image demo:1` แล้ว deploy manifest ข้างต้นพร้อม Redis
3. ยิง request ต่อเนื่องระหว่างเปลี่ยนเวอร์ชัน ต้องไม่มี request ที่ล้มเหลว ถ้ามี ให้ศึกษา graceful shutdown และ `preStop`
4. ใส่ label `pod-security.kubernetes.io/enforce=restricted` ให้ namespace แล้วแก้จนทุก Pod ผ่าน
5. **ทำให้พัง 5 แบบ:** tag ผิด, label ของ Service ไม่ตรง, memory limit 20Mi, readiness path ผิด, ขอ CPU 100 core แต่ละแบบให้เพื่อนหรือ script สุ่ม แล้วจับเวลาที่หาเจอ

## เช็กความเข้าใจ

1. readiness กับ liveness ไม่ผ่าน ผลต่างกันอย่างไร
2. Pod เป็น `Running` แต่เรียกผ่าน Service ไม่ได้ ตรวจอะไรก่อน
3. ทำไมค่าใน Secret ที่เป็น base64 จึงไม่ปลอดภัย

<details><summary>เฉลย</summary>

1. readiness ถอด Pod ออกจาก Service ส่วน liveness restart container
2. EndpointSlice ว่างหรือไม่ ถ้าว่างให้ตรวจ label selector และ readiness
3. base64 เป็นการแปลงรูปแบบ ใครอ่านได้ก็ถอดกลับได้ ต้องคุมด้วย RBAC และเข้ารหัสใน etcd
</details>

[← ก่อนหน้า](07-iac.md) · [ถัดไป: GitOps →](09-gitops.md)
