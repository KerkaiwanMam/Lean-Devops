# 8.1 Cluster แรก และสิ่งที่เกิดหลัง `kubectl apply`

**จบตอนนี้ทำได้:** เปิด cluster 3 เครื่องในคอมพิวเตอร์ตัวเอง นำแอปขึ้น และเล่าได้ว่าแต่ละส่วนของ Kubernetes ทำอะไรตั้งแต่กด Enter จนแอปตอบ

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [บท 4](../04-containers.md) ตอน 4.1–4.5

## 1. Compose ยังขาดอะไร

ในบท 4 `docker compose up` เปิดแอปพร้อม Redis ได้ครบ แล้วจะใช้ Kubernetes ทำไม ลองถามคำถามเหล่านี้กับ Compose

| เหตุการณ์ | Compose | Kubernetes |
|---|---|---|
| เครื่องดับทั้งเครื่อง | แอปหายไปด้วย | ย้ายไปเปิดบนเครื่องอื่นเอง |
| เปลี่ยนเวอร์ชันตอนมีคนใช้ | มีช่วงที่เรียกไม่ได้ | ทยอยเปลี่ยนทีละตัว |
| คนเข้าเยอะขึ้น 5 เท่า | เพิ่มเองด้วยมือ บนเครื่องเดียว | เพิ่มเองตาม CPU ข้ามหลายเครื่อง |
| 20 ทีมใช้เครื่องร่วมกัน | แยกกันเอาเอง | มีขอบเขต สิทธิ์ และโควตาต่อทีม |

สิ่งที่ต้องจ่ายคือความซับซ้อน มีชิ้นส่วนเพิ่มหลายสิบอย่างและต้องอัปเดตทุกไม่กี่เดือน **แอปไม่กี่ตัวที่รันบนเครื่องเดียวได้ ไม่จำเป็นต้องใช้** Compose หรือบริการอย่าง ECS มักคุ้มกว่า ข้อนี้ถูกถามในสัมภาษณ์บ่อย คนที่ตอบได้ว่าเมื่อไร *ไม่* ควรใช้ น่าเชื่อกว่าคนที่ตอบว่าใช้เสมอ

## 2. เปิด cluster

**Cluster** คือกลุ่มเครื่องที่ Kubernetes มองเป็นเครื่องใหญ่เครื่องเดียว แต่ละเครื่องเรียกว่า **node** เราใช้ **kind** ซึ่งให้ container หนึ่งตัวแสดงเป็นหนึ่ง node จึงได้ 3 node บนเครื่องเดียวโดยไม่มีค่าใช้จ่าย

ติดตั้งสองอย่าง

- [kind](https://kind.sigs.k8s.io/docs/user/quick-start/#installation) ตัวสร้าง cluster
- [kubectl](https://kubernetes.io/docs/tasks/tools/) คำสั่งที่ใช้คุยกับ cluster อ่านว่า "คิวบ์-คอนโทรล" หรือ "คิวบ์-ซีทีแอล"

```bash
cd labs/k8s
./up.sh
```

[`up.sh`](../../labs/k8s/up.sh) สร้าง cluster จาก [`kind.yaml`](../../labs/k8s/kind.yaml) แล้ว build แอป `demo` สองเวอร์ชันใส่เข้าไป

```console
$ kubectl get nodes
NAME                STATUS   ROLES           AGE     VERSION
lab-control-plane   Ready    control-plane   2m19s   v1.37.0
lab-worker          Ready    <none>          2m7s    v1.37.0
lab-worker2         Ready    <none>          2m7s    v1.37.0
```

ใช้ RAM ราว 2 GB ปิดเมื่อเลิกด้วย `kind delete cluster --name lab`

**`kubectl` รู้ได้อย่างไรว่าคุยกับ cluster ไหน** มันอ่านไฟล์ `~/.kube/config` ซึ่งเก็บหลาย cluster ได้ ชุดหนึ่งเรียกว่า **context**

```console
$ kubectl config get-contexts
CURRENT   NAME       CLUSTER    AUTHINFO   NAMESPACE
*         kind-lab   kind-lab   kind-lab
```

> **นิสัยที่ช่วยชีวิต:** ก่อนสั่งลบหรือแก้ ให้ดู context ก่อนทุกครั้ง คำสั่งเดียวกันลบได้ทั้งเครื่องฝึกและ production ต่างกันแค่ดาวหน้าชื่อ

## 3. นำแอปขึ้น

สร้างพื้นที่ของเราก่อน **Namespace** คือการแบ่ง cluster เป็นห้อง ชื่อซ้ำกันได้ถ้าอยู่คนละห้อง

```bash
kubectl create namespace shop
kubectl config set-context --current --namespace=shop   # ต่อไปไม่ต้องพิมพ์ -n shop
kubectl apply -f examples/first.yaml
```

ไฟล์ [`first.yaml`](../../labs/k8s/examples/first.yaml) มีสองส่วน ทุก object ใน Kubernetes มีโครงเดียวกัน

```yaml
apiVersion: apps/v1        # อยู่ในกลุ่ม API ไหน
kind: Deployment           # เป็นของชนิดไหน
metadata:
  name: demo               # ชื่อ ไม่ซ้ำใน namespace
spec:                      # สิ่งที่เราต้องการ
  replicas: 3
  selector:
    matchLabels: { app: demo }
  template:                # แบบของ Pod ที่จะสร้าง
    metadata:
      labels: { app: demo }
    spec:
      containers:
        - name: demo
          image: demo:1
          ports:
            - name: http
              containerPort: 8080
```

ดูทีละวินาทีด้วย `kubectl get pods --watch`

```console
NAME                    READY   STATUS              RESTARTS   AGE
demo-566bb6446f-dj8p9   0/1     Pending             0          0s
demo-566bb6446f-dj8p9   0/1     ContainerCreating   0          0s
demo-566bb6446f-dj8p9   1/1     Running             0          1s
```

เรียกดูจากเครื่องเรา

```console
$ kubectl port-forward svc/demo 8080:80 &
$ curl localhost:8080/version
{"version":"1"}
```

`port-forward` คืออุโมงค์จากเครื่องเราเข้า cluster ใช้ตรวจงานเท่านั้น ไม่ใช่ทางให้ผู้ใช้เข้า ทางจริงอยู่ในตอน 8.3

### ถ้าเจอ `ErrImagePull`

ครั้งแรกที่เราลอง ยังไม่ได้ใส่ image เข้า cluster

```console
NAME    READY   STATUS         RESTARTS   AGE
hello   0/1     ErrImagePull   0          3s

Failed to pull image "demo:1": ... failed to resolve reference "docker.io/library/demo:1"
```

**node มีที่เก็บ image ของตัวเอง ไม่เห็น image ใน Docker ของเรา** หาไม่เจอจึงไปถาม Docker Hub ซึ่งไม่มีอยู่แล้ว แก้ด้วย `kind load docker-image demo:1 --name lab` ใน cluster จริงคือ push เข้า registry (ตอน 5.5)

## 4. เกิดอะไรขึ้นบ้างหลังกด Enter

Kubernetes ทำงานด้วยแนวคิดเดียว เราบอก **สภาพที่ต้องการ** ไม่ใช่ขั้นตอน แล้วมีโปรแกรมหลายตัวคอยเทียบของจริงกับที่ต้องการ ต่างกันตรงไหนก็แก้ตรงนั้น วนไปไม่หยุด วงจรนี้เรียกว่า **reconcile**

```mermaid
sequenceDiagram
  participant You as kubectl
  participant API as API server
  participant DB as etcd
  participant CM as controller-manager
  participant S as scheduler
  participant K as kubelet บน node
  You->>API: ต้องการ demo 3 ตัว
  API->>DB: ตรวจสิทธิ์ ตรวจรูปแบบ แล้วจด
  CM->>API: เห็นว่ามี 0 จาก 3 จึงสร้าง Pod 3 ตัว
  S->>API: เห็น Pod ที่ยังไม่มีเครื่อง จึงเลือก node ให้
  K->>API: เห็น Pod ที่เป็นของเครื่องตัวเอง
  K->>K: ดึง image เปิด container
  K->>API: รายงานว่าเปิดแล้ว
```

| ส่วน | หน้าที่ | เปรียบเทียบ |
|---|---|---|
| **API server** | ทางเข้าเดียวของทุกคำสั่ง ตรวจสิทธิ์และรูปแบบ | เคาน์เตอร์รับเรื่อง |
| **etcd** | ฐานข้อมูลที่จำทุกอย่าง | สมุดทะเบียน |
| **controller-manager** | เทียบของจริงกับที่ต้องการแล้วแก้ | หัวหน้ากะที่เดินนับคน |
| **scheduler** | เลือกว่า Pod ควรไปอยู่เครื่องไหน | คนจัดที่นั่ง |
| **kubelet** | มีทุก node เปิดและดูแล container | พนักงานประจำเครื่อง |
| **kube-proxy** | มีทุก node ทำให้ Service ใช้งานได้ | ป้ายบอกทาง |

สี่ตัวแรกรวมเรียกว่า **control plane** ไม่มีใครสั่งใครตรง ๆ ทุกตัวเฝ้าดู API server แล้วทำงานส่วนของตัวเอง ใน kind เห็นทั้งหมดได้

```console
$ kubectl get pods -n kube-system
coredns-559f6c778d-69kjs                    1/1     Running
etcd-lab-control-plane                      1/1     Running
kube-apiserver-lab-control-plane            1/1     Running
kube-controller-manager-lab-control-plane   1/1     Running
kube-proxy-965vr                            1/1     Running
kube-scheduler-lab-control-plane            1/1     Running
```

ร่องรอยของลำดับข้างบนดูได้จาก **event** ซึ่งเป็นบันทึกที่แต่ละส่วนเขียนไว้

```console
$ kubectl get events --sort-by=.metadata.creationTimestamp
Normal   SuccessfulCreate    replicaset/demo-566bb6446f   Created pod: demo-566bb6446f-82lxz
Normal   Scheduled           pod/demo-566bb6446f-82lxz    Successfully assigned shop/demo-566bb6446f-82lxz to lab-worker2
Normal   Pulled              pod/demo-566bb6446f-82lxz    Container image "demo:1" already present on machine
Normal   Created             pod/demo-566bb6446f-82lxz    Container created
Normal   Started             pod/demo-566bb6446f-82lxz    Container started
```

## 5. พิสูจน์ว่ามันซ่อมตัวเอง

ลบ Pod หนึ่งตัวแล้วดูรายการ

```console
$ kubectl delete pod demo-566bb6446f-82lxz
$ kubectl get pods
NAME                    READY   STATUS    RESTARTS   AGE
demo-566bb6446f-4jldf   1/1     Running   0          32s
demo-566bb6446f-dj8p9   1/1     Running   0          33s
demo-566bb6446f-zs9vd   1/1     Running   0          33s
```

`4jldf` คือตัวใหม่ เราไม่ได้สั่งสร้าง แต่เราเคยบอกไว้ว่าต้องมี 3

### ใครเป็นคนสร้าง: ทดลองปิด controller-manager

บน control plane ย้ายไฟล์ของ controller-manager ออก มันจะหยุดทำงาน แล้วลบ Pod อีกตัว รอ 6 วินาที

```bash
docker exec lab-control-plane mv /etc/kubernetes/manifests/kube-controller-manager.yaml /root/
kubectl delete pod <ชื่อ Pod>
```

```console
$ kubectl get deployment demo
NAME   READY   UP-TO-DATE   AVAILABLE   AGE
demo   3/3     3            3           8m25s

$ kubectl get pods -l app=demo
NAME                    READY   STATUS    RESTARTS   AGE
demo-6f854697b7-t22v6   1/1     Running   0          8m25s
demo-6f854697b7-wj2rd   1/1     Running   0          3m50s
```

ได้ความรู้สองอย่างจากผลนี้

1. **ไม่มีใครสร้างตัวที่สาม** การซ่อมตัวเองคืองานของ controller ไม่ใช่เวทมนตร์ของ Kubernetes
2. **Deployment บอกว่า `3/3` ทั้งที่เหลือ 2** ตัวเลขนี้คือสิ่งที่ controller *จดไว้ครั้งล่าสุด* ไม่ใช่การนับสด เมื่อคนจดหยุดทำงาน ตัวเลขก็ค้าง

แอปอีกสองตัวยังทำงานปกติ control plane ล่มจึงไม่ได้แปลว่าแอปล่มทันที แต่ไม่มีใครซ่อมหรือเปลี่ยนอะไรให้ นำไฟล์กลับไป Pod ตัวที่สามกลับมาภายใน 22 วินาที

```bash
docker exec lab-control-plane mv /root/kube-controller-manager.yaml /etc/kubernetes/manifests/
```

## 6. ไฟล์คือความจริง

มีคนแก้ด้วยมือเป็น 5 ตัว

```console
$ kubectl scale deployment demo --replicas=5
$ kubectl diff -k kustomize/base
-  replicas: 5
+  replicas: 3
$ kubectl apply -k kustomize/base
```

`diff` บอกก่อนว่า `apply` จะเปลี่ยนอะไร และ `apply` ดึงกลับมาเป็น 3 ตามไฟล์ การแก้ด้วยมือจึงหายไปใน deploy ครั้งถัดไปโดยไม่มีใครเตือน **แก้ที่ไฟล์ใน Git เสมอ** บท 9 จะให้โปรแกรมทำขั้นนี้แทนคน (`-k` อธิบายในตอน 8.9)

## 7. คำสั่งที่ใช้ทุกวัน

| อยากรู้ | คำสั่ง |
|---|---|
| มีอะไรบ้าง | `kubectl get pods` เพิ่ม `-o wide` ดู node และ IP |
| ทำไมเป็นแบบนี้ | `kubectl describe pod <ชื่อ>` อ่านท้ายสุดก่อน |
| แอปพูดว่าอะไร | `kubectl logs <ชื่อ>` เพิ่ม `--previous` ดูตัวที่ตายไปแล้ว |
| เข้าไปข้างใน | `kubectl exec -it <ชื่อ> -- sh` |
| ใส่ค่าอะไรได้บ้าง | `kubectl explain deployment.spec.strategy` |
| ชื่อย่อ | `kubectl api-resources` เช่น `po`, `deploy`, `svc`, `ns` |

`kubectl explain` คือเอกสารในตัวที่ตรงกับเวอร์ชันของ cluster เสมอ ใช้ในห้องสอบได้ด้วย

## 8. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ทุกผลลัพธ์มาจาก kind v0.33.0 กับ Kubernetes v1.37.0 (node 3 ตัว) บางบรรทัดตัดให้สั้น เครื่องทดสอบของเราใช้ cgroup รุ่นเก่า จึงต้องเพิ่มค่าให้ kind เอง ส่วน `kind.yaml` ใน repo ใช้ตามเดิมบน GitHub Actions ยังไม่ได้ลองบน Docker Desktop

## แบบฝึก

1. เปิด cluster นำ `first.yaml` ขึ้น แล้วเรียก `/version` ผ่าน `port-forward`
2. เปลี่ยนเป็น 6 ตัวด้วยการแก้ไฟล์ แล้วดูว่ากระจายไปเครื่องไหนบ้าง
3. เปิดหน้าต่างหนึ่งไว้ด้วย `kubectl get pods --watch` ลบ Pod ในอีกหน้าต่าง จดลำดับสถานะ
4. ใช้ `kubectl explain` หาว่า `restartPolicy` ใส่ค่าอะไรได้บ้าง
5. **ทำให้พัง:** ทำหัวข้อ 5 ซ้ำกับ `kube-scheduler.yaml` แทน ลบ Pod แล้วทายก่อนว่าจะเห็นสถานะอะไร
6. **โจทย์ซ่อม:** เพื่อนบอกว่า "ลบ Pod ทิ้งแล้วมันกลับมาอีก ลบไม่ได้" ควรลบอะไร

<details><summary>แนวตอบข้อ 5 และ 6</summary>

ข้อ 5: controller สร้าง Pod ให้ แต่ไม่มีใครเลือกเครื่อง จึงค้างที่ `Pending` และไม่มี event บอกเหตุผล เพราะคนที่เขียน event คือ scheduler ที่ปิดอยู่

ข้อ 6: ลบ Deployment ตราบใดที่ยังมีคนประกาศว่าต้องมี 3 ตัว Pod จะกลับมาเสมอ
</details>

## เช็กความเข้าใจ

1. ใครเป็นคนเลือกว่า Pod จะอยู่เครื่องไหน และใครเป็นคนเปิด container
2. control plane ล่มหนึ่งชั่วโมง ผู้ใช้แอปเห็นอะไร
3. ทำไม `kubectl get deployment` บอก 3/3 ทั้งที่มี 2 ตัวได้
4. แก้จำนวน Pod ด้วย `kubectl scale` แล้วพรุ่งนี้กลับเป็นค่าเดิม เกิดจากอะไร

<details><summary>เฉลย</summary>

1. scheduler เลือก kubelet บนเครื่องนั้นเปิด
2. แอปยังใช้ได้ แต่ถ้ามี Pod หรือเครื่องพังระหว่างนั้นจะไม่มีใครเปิดทดแทน และ deploy ไม่ได้
3. เป็นค่าที่ controller จดไว้ ถ้า controller หยุดทำงาน ค่าจะค้าง
4. มีคนหรือ pipeline รัน `apply` จากไฟล์ที่ยังเป็นค่าเดิม
</details>

## อ่านต่อ

- [Kubernetes components](https://kubernetes.io/docs/concepts/overview/components/)
- [Learn Kubernetes Basics](https://kubernetes.io/docs/tutorials/kubernetes-basics/)

[บท 8](../08-kubernetes.md) · [ถัดไป: 8.2 Pod และ Deployment →](2-workloads.md)
