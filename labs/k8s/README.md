# Lab Kubernetes

cluster 3 เครื่องใน Docker ด้วย kind ใช้กับ[บทที่ 8](../../lessons/08-kubernetes.md) ไม่มีค่าใช้จ่าย

**ต้องมี:** Docker, [kind](https://kind.sigs.k8s.io/docs/user/quick-start/#installation), [kubectl](https://kubernetes.io/docs/tasks/tools/), [Helm 4](https://helm.sh/docs/intro/install/) (เฉพาะตอน 8.9) และ memory ว่างราว 4 GB

```bash
./up.sh                        # สร้าง cluster และใส่ demo:1, demo:2
kubectl apply -f examples/first.yaml
```

| ไฟล์ | ทำอะไร | ตอน |
|---|---|---|
| `up.sh`, `kind.yaml` | สร้าง cluster | 8.1 |
| `addons.sh metrics` / `gateway` | metrics-server / Envoy Gateway | 8.7 / 8.3 |
| `load.sh [วินาที] [url]` | ยิงจากใน cluster แล้วนับว่าพลาดกี่ครั้ง | 8.4 |
| `examples/` | ตัวอย่างสั้นของแต่ละเรื่อง | ทุกตอน |
| `kustomize/` | แอปแบบครบ ใช้กับ dev และ prod | 8.9 |
| `chart/` | แอปเดียวกันแบบ Helm | 8.9 |
| `drills/` | [โจทย์ซ่อม 12 ข้อ](drills/README.md) | 8.10 |
| `etcd.sh backup` / `restore` | สำรองและกู้ทั้ง cluster | 8.11 |
| `test.sh` | ตรวจทุกอย่างข้างบน CI ใช้ตัวนี้ | |

## ตรวจทั้งหมดเอง

```bash
./test.sh release     # อัปเดตระหว่างมี traffic ต้องพลาด 0
./test.sh network     # NetworkPolicy, RBAC, Gateway
./test.sh scale       # HPA
./test.sh package     # Kustomize, Helm
./test.sh restore     # etcd
./drills/all.sh       # โจทย์ทั้ง 12 ข้อ
```

แต่ละชุดควรเริ่มจาก cluster ใหม่ บน GitHub จึงแยกเครื่องกัน

## ลบ

```bash
kind delete cluster --name lab
```

## เปิดไม่ขึ้น

| อาการ | ลอง |
|---|---|
| ค้างที่ `Starting control-plane` | เพิ่ม memory ให้ Docker Desktop |
| `too many open files` ใน log ของ Pod | [เพิ่มค่า inotify](https://kind.sigs.k8s.io/docs/user/known-issues/#pod-errors-due-to-too-many-open-files) |
| `ImagePullBackOff` ของ `demo` | ยังไม่ได้ `kind load docker-image demo:1 --name lab` |
| NetworkPolicy ไม่กั้น | kernel ของเครื่องอาจไม่รองรับ ดู log ของ `kindnet` ใน `kube-system` |
