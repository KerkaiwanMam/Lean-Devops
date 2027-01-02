# 8.11 ดูแล cluster: สำรอง กู้คืน อัปเกรด

**จบตอนนี้ทำได้:** สำรอง cluster แล้วกู้กลับมาได้จริง วางแผนอัปเกรดโดยไม่ข้ามกฎเวอร์ชัน รู้ว่าเครื่องเสียต้องดูอะไร และทำโจทย์จับเวลาแบบข้อสอบ CKA

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + โจทย์จับเวลา 1 ชั่วโมง · **ต้องรู้ก่อน:** [8.1](1-start.md), [8.7](7-scheduling.md)

## 1. งานไหนเป็นของใคร

| งาน | ติดตั้งเอง (kubeadm) | EKS, GKE, AKS |
|---|---|---|
| etcd และ control plane | เรา | ผู้ให้บริการ |
| สำรอง etcd | เรา | ผู้ให้บริการ (เราเข้าไม่ถึง) |
| สั่งอัปเกรด | เรา ทุกขั้น | เรากดเริ่ม |
| อัปเกรด node | เรา | ส่วนใหญ่ยังเป็นเรา |
| ของที่ติดตั้งเพิ่ม | เรา | เรา |
| ข้อมูลใน volume | **เรา** | **เรา** |

ใช้ EKS ก็ยังควรรู้ตอนนี้ เพราะกฎเวอร์ชัน, drain และการสำรองข้อมูลของแอปเป็นงานของเราเสมอ

## 2. สำรอง etcd

ทุก object อยู่ใน etcd เสียไปโดยไม่มีสำรองคือต้องสร้าง cluster ใหม่ ทำได้ในคำสั่งเดียว

```console
$ ./etcd.sh backup
+----------+----------+------------+------------+---------+
|   HASH   | REVISION | TOTAL KEYS | TOTAL SIZE | VERSION |
+----------+----------+------------+------------+---------+
|      ... |    10667 |       1111 |      26 MB |   3.7.0 |
+----------+----------+------------+------------+---------+
```

ข้างในคือ `etcdctl snapshot save` ที่ต่อเข้า etcd ด้วยใบรับรอง แล้ว `etcdutl snapshot status` ตรวจว่าไฟล์อ่านได้ **สำรองที่ไม่เคยตรวจอาจใช้ไม่ได้**

ต้องรู้สามข้อ

1. **มี Secret ทุกตัวแบบอ่านได้** ถ้าไม่ได้เปิด encryption at rest (ตอน 8.5) เก็บเหมือนเก็บรหัสผ่าน
2. **ไม่มีข้อมูลใน volume** มีแค่ว่า PVC ชื่ออะไร ข้อมูลใน Redis ต้องสำรองแยก
3. **ต้องเอาออกไปนอกเครื่อง** script ฝึกเก็บไว้ที่เดิม ของจริงส่งเข้า S3

## 3. กู้คืน แล้วดูว่าอะไรหายบ้าง

ทดลองจริง: สร้าง ConfigMap `before` → สำรอง → ลบ `before` กับ Deployment `demo` แล้วสร้าง `after` → กู้

```console
$ ./etcd.sh restore
$ kubectl get configmap,deployment
configmap/before        ← กลับมา
deployment.apps/demo    ← กลับมา พร้อม Pod
                        ← after หายไป
```

ใช้เวลา **37 วินาที** เป็นการย้อนเวลา *ทั้ง cluster* ทุกอย่างที่สร้างหลังสำรองหายไป จึงเป็นทางสุดท้าย ลบผิดตัวเดียวให้ `apply` จาก Git

ลำดับที่ถูก ([เอกสาร](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/#restoring-an-etcd-cluster))

1. แตก snapshot เป็นโฟลเดอร์ใหม่ ยังไม่แตะของเดิม
2. **หยุด API server ทุกตัว** บน kubeadm คือย้ายไฟล์ออกจาก `/etc/kubernetes/manifests` kubelet จะปิดให้เอง
3. สลับโฟลเดอร์ข้อมูล เก็บของเดิมไว้
4. ย้ายไฟล์กลับ แล้วรอ `/readyz`

เราใส่ `--bump-revision` ให้เลขลำดับกระโดดไปข้างหน้า ไม่อย่างนั้น controller ที่จำเลขสูงกว่าไว้จะคิดว่าไม่มีอะไรเปลี่ยน

> **เรื่องจริง:** script นี้ผ่านบนเครื่องเรา แต่ล้มบน GitHub เพราะ `hostname -i` ตอบเป็น IPv6 จึงได้ URL ที่ผิด `invalid port ":f853:..."` เราเปลี่ยนไปถาม IP จาก `kubectl get node` **script กู้คืนที่ไม่เคยรันบนเครื่องอื่น ยังไม่ใช่แผนกู้คืน**

### ถ้าทุกอย่างอยู่ใน Git

ทีมที่ใช้ GitOps (บท 9) มักกู้ด้วยการสร้าง cluster ใหม่แล้วให้ดึงจาก Git ส่วนข้อมูลกู้จากสำรองของ volume หรือใช้ database ข้างนอก วิธีนี้ซ้อมง่ายกว่า และใช้ย้าย cloud ได้ด้วย

## 4. อัปเกรด

Kubernetes ออกรุ่นย่อยใหม่ราวปีละ 3 ครั้ง ดูแล 3 รุ่นล่าสุด แต่ละรุ่นได้ patch ราว 1 ปี **ไม่อัปเกรดไม่ใช่ทางเลือก** ต้องวางไว้ในปฏิทิน ดูวันหมดอายุที่ [หน้า releases](https://kubernetes.io/releases/)

### กฎความต่างของเวอร์ชัน

| ส่วน | เทียบกับ API server |
|---|---|
| kubelet | เก่ากว่าได้ไม่เกิน 3 รุ่นย่อย **ใหม่กว่าไม่ได้** |
| controller-manager, scheduler | ไม่ใหม่กว่า เก่ากว่าได้ 1 |
| kubectl | ห่างได้ 1 ทั้งสองทาง |

จึงได้ลำดับที่ต้องจำ: **control plane ก่อน แล้วค่อย node** และ control plane ขึ้นทีละรุ่นย่อย ห้ามข้าม

### ก่อนอัปเกรด

- [ ] อ่าน changelog หา API ที่จะถูกถอด
- [ ] ของที่ติดตั้งเพิ่มรองรับรุ่นใหม่ (network plugin, Gateway, metrics-server)
- [ ] สำรอง และเคยซ้อมกู้แล้ว
- [ ] ทำกับ cluster ทดสอบก่อน ใช้งานอย่างน้อยหลายวัน
- [ ] `kubectl get pdb -A` ไม่มีตัวที่ `ALLOWED DISRUPTIONS` เป็น 0

หา API เก่าที่ยังมีคนเรียกอยู่

```bash
kubectl get --raw /metrics | grep apiserver_requested_deprecated_apis
```

### ทีละ node

```bash
kubectl drain <node> --ignore-daemonsets --delete-emptydir-data
# อัปเกรด kubelet แล้วเปิดใหม่ หรือสร้างเครื่องใหม่มาแทน
kubectl uncordon <node>
```

บน cloud นิยมสร้างเครื่องใหม่แทนการแก้เครื่องเดิม ย้อนกลับง่ายกว่า หลังเสร็จ Pod จะกองอยู่เครื่องที่ทำก่อน ใช้ `rollout restart` กระจาย (ตอน 8.7)

## 5. ใบรับรองหมดอายุ

ทุกส่วนคุยกันด้วยใบรับรองที่ kubeadm ออกให้ **อายุ 1 ปี**

```console
$ docker exec lab-control-plane kubeadm certs check-expiration
CERTIFICATE                EXPIRES                  RESIDUAL TIME
admin.conf                 Jan 01, 2028 16:53 UTC   364d
apiserver                  Jan 01, 2028 16:53 UTC   364d
etcd-server                Jan 01, 2028 16:53 UTC   364d
```

`kubeadm upgrade` ต่ออายุให้อัตโนมัติ cluster ที่ไม่ถูกอัปเกรดเกินปีจึงพังพร้อมกันทั้งหมด อาการคือ `kubectl` ตอบ `x509: certificate has expired` ต่อเองด้วย `kubeadm certs renew all` แล้วเปิด control plane ใหม่

## 6. เครื่องเสีย

เราปิด kubelet ที่ `lab-worker2` หลัง 47 วินาที

```console
$ kubectl describe node lab-worker2
Type    Status    Reason              Message
Ready   Unknown   NodeStatusUnknown   Kubelet stopped posting node status.
```

`Unknown` ไม่ใช่ `False` แปลว่า *ไม่ได้ข่าว* ไม่ได้แปลว่ารู้ว่าเสีย ระหว่าง 47 วินาทีนั้น cluster ยังส่ง Pod ใหม่ไปเครื่องนี้ เรา deploy พอดีจึงค้าง

```console
error: timed out waiting for the condition
Waiting for deployment "web" rollout to finish: 1 of 3 updated replicas are available...
```

ไล่ที่ตัวเครื่อง

```bash
systemctl status kubelet
journalctl -u kubelet --since "10 min ago"
df -h; free -m
crictl ps -a                # ดู container โดยไม่ผ่าน API server
```

ใน kind เข้าเครื่องด้วย `docker exec -it lab-worker2 bash` เรา `systemctl start kubelet` แล้วกลับเป็น `Ready` ทันที

**API server ล่ม** `kubectl` ใช้ไม่ได้เลย แต่แอปที่เปิดอยู่ยังทำงาน เข้าเครื่อง control plane แล้วดู `crictl ps -a`, `crictl logs` กับไฟล์ใน `/etc/kubernetes/manifests` พิมพ์ผิดตัวเดียวในนั้นก็เปิดไม่ขึ้น

## 7. ตรวจสุขภาพประจำสัปดาห์

```bash
kubectl get nodes
kubectl get pods -A | grep -vE 'Running|Completed'
kubectl get pdb -A
kubectl top nodes
kubectl get --raw '/readyz?verbose' | tail -3
```

ทำด้วยมือเพื่อฝึก แล้วเปลี่ยนเป็นการแจ้งเตือนในบท 10

## 8. โจทย์จับเวลาแบบ CKA

CKA เป็นข้อสอบลงมือทำ สัดส่วนจาก [หลักสูตรทางการ](https://github.com/cncf/curriculum): Troubleshooting 30%, Cluster Architecture 25%, Services & Networking 20%, Workloads & Scheduling 15%, Storage 10%

**กติกา:** 60 นาที เปิดได้เฉพาะ kubernetes.io และ `kubectl explain` ทำใน namespace `exam` เริ่มด้วย `kubectl create namespace exam` image ใช้ `demo:1`, `demo:2` และ `busybox:1.37` ข้อ 7 กับ 11 ต้องมี metrics-server

1. สร้าง Deployment `web` 3 ตัว แล้วเปิด Service port 80 ไปที่ 8080
2. เปลี่ยนเป็น `demo:2` แล้วย้อนกลับ
3. สร้าง ServiceAccount `ci` ที่ดูและสร้าง Deployment ได้ แต่ลบไม่ได้ แล้วพิสูจน์
4. สร้าง ConfigMap `app` ที่มี `COLOR=blue` แล้วให้ `web` ใช้ทั้งหมดเป็น environment
5. สร้าง PVC 100Mi แล้วให้ Pod `writer` เขียนไฟล์ลงไป
6. สร้าง CronJob ทุก 5 นาที ที่พิมพ์เวลา
7. ให้ `web` ขยายเองระหว่าง 2–5 ตัวที่ CPU 70%
8. ให้เรียก `web` ได้จาก Pod ที่มี label `role=client` เท่านั้น แล้วพิสูจน์
9. ให้เพื่อนรัน `docker exec lab-worker2 systemctl stop kubelet` แล้วซ่อม
10. สำรอง etcd
11. หา Pod ที่ใช้ CPU มากที่สุดในทั้ง cluster
12. ทำโจทย์ซ่อมข้อ 7 และ 8 จาก `drills`

<details><summary>แนวตอบ</summary>

```bash
alias k='kubectl -n exam'

# 1
k create deployment web --image=demo:1 --replicas=3
k expose deployment web --port=80 --target-port=8080
# 2
k set image deployment/web demo=demo:2
k rollout status deployment/web
k rollout undo deployment/web
# 3
k create serviceaccount ci
k create role deployer --verb=get,list,create --resource=deployments
k create rolebinding ci-deployer --role=deployer --serviceaccount=exam:ci
k auth can-i create deployments --as=system:serviceaccount:exam:ci   # yes
k auth can-i delete deployments --as=system:serviceaccount:exam:ci   # no
# 4
k create configmap app --from-literal=COLOR=blue
k set env deployment/web --from=configmap/app
k exec deploy/web -- printenv COLOR
# 6
k create cronjob tick --image=busybox:1.37 --schedule='*/5 * * * *' -- date
# 7
k set resources deployment web --requests=cpu=50m
k autoscale deployment web --cpu=70% --min=2 --max=5
# 11
kubectl top pod -A --sort-by=cpu --no-headers | head -1
```

ข้อ 5 ใช้ [`pvc.yaml`](../../labs/k8s/examples/pvc.yaml) ข้อ 8 ใช้ [`networkpolicy.yaml`](../../labs/k8s/examples/networkpolicy.yaml) เป็นต้นแบบ ข้อ 9 และ 10 อยู่ในหัวข้อ 6 และ 2

**เร็วขึ้นได้ด้วย `--dry-run=client -o yaml`** สร้างโครงไฟล์แล้วค่อยแก้ ไม่ต้องจำรูปแบบ

ข้อ 7 ขึ้น `<unknown>` ช่วงแรกเป็นปกติ ของเราใช้ 45 วินาทีจึงเห็น `cpu: 2%/70%` ถ้าเกินสองนาทียังไม่ขึ้น ดู `kubectl describe hpa web` ลืม requests จะบอกว่า `missing request for cpu` และไม่มีวันขยาย
</details>

## 9. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

สำรองและกู้ etcd รันจริงทั้งในเครื่องและบน GitHub Actions ปิด kubelet และคำสั่งในแนวตอบข้อ 1–4, 6, 7 และ 11 รันจริง ยังไม่ได้ลอง: `kubeadm upgrade`, ต่ออายุใบรับรอง, control plane หลายเครื่อง และ EKS

## แบบฝึก

1. สำรอง ลบ namespace ทั้งอัน แล้วกู้ จับเวลา
2. เขียนขั้นตอนกู้หนึ่งหน้า แล้วให้คนอื่นทำตามโดยคุณไม่พูด
3. drain ทีละเครื่องจนครบ ระหว่างยิง `load.sh` ต้องพลาด 0 ครั้ง
4. **ทำให้พัง:** ย้าย `kube-scheduler.yaml` ออกจาก `/etc/kubernetes/manifests` แล้วให้เพื่อนหาว่าทำไม Pod ใหม่ไม่เปิด
5. ทำโจทย์จับเวลาอีกครั้งในอีกหนึ่งสัปดาห์ เทียบเวลา

## เช็กความเข้าใจ

1. สำรอง etcd แล้ว ข้อมูลใน Redis ปลอดภัยไหม
2. API server รุ่น 1.37 ใช้ kubelet 1.38 ได้ไหม
3. node เป็น `NotReady` ดูอะไรก่อน
4. ทำไม cluster ที่ไม่มีใครแตะเลยหนึ่งปีถึงพัง

<details><summary>เฉลย</summary>

1. ไม่ etcd เก็บแค่รายชื่อ object ข้อมูลใน volume ต้องสำรองแยก
2. ไม่ได้ kubelet ห้ามใหม่กว่า API server
3. `describe node` แล้วเข้าเครื่องดู kubelet, disk และ memory
4. ใบรับรองของ kubeadm อายุ 1 ปี
</details>

## อ่านต่อ

- [Operating etcd](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/) · [Version skew policy](https://kubernetes.io/releases/version-skew-policy/)
- [Upgrading kubeadm clusters](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/)

[← 8.10](10-debug.md) · [สอบจบบท](../08-kubernetes.md#สอบจบบท) · [ถัดไป: ขึ้น AWS จริง →](12-aws-choices.md)
