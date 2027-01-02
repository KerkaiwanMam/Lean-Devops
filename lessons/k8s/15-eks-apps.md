# 8.15 แอปบน EKS: สิทธิ์ของ Pod, load balancer, disk

**จบตอนนี้ทำได้:** ให้ Pod ใช้ AWS โดยไม่มี key เปิดเว็บผ่าน load balancer เก็บข้อมูลบน EBS และไล่อาการ "ค้างเฉย ๆ" ของสามเรื่องนี้ได้

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [8.6](6-storage-jobs.md), [8.8](8-security.md), [8.14](14-eks.md) · **ค่าใช้จ่าย:** ไม่มี ใช้ kind

manifest ของ `demo` ใช้ชุดเดิมจากตอน 8.9 ไม่แก้สักบรรทัด ที่เพิ่มคือส่วนต่อกับ AWS เท่านั้น

| โฟลเดอร์ | ของใคร |
|---|---|
| [`labs/eks/platform`](../../labs/eks/platform/kustomization.yaml) | ทั้ง cluster: StorageClass, IngressClass, NodePool |
| [`labs/eks/shop`](../../labs/eks/shop/kustomization.yaml) | แอป: ชุดเดิม + Ingress + Job ที่ใช้สิทธิ์ AWS |

## 1. สิทธิ์ของ Pod

### สองวิธีที่ไม่ควรทำ

- **ใส่ access key ใน Secret** ไม่หมดอายุ หลุดแล้วใช้จากที่ไหนก็ได้
- **ใส่สิทธิ์ที่ role ของเครื่อง** ทุก Pod บนเครื่องนั้นได้สิทธิ์หมด รวมตัวที่ถูกเจาะ

### Pod Identity

ผูก role กับ ServiceAccount หนึ่งตัวใน namespace หนึ่ง

```hcl
resource "aws_eks_pod_identity_association" "greeter" {
  cluster_name    = aws_eks_cluster.main.name
  namespace       = "shop"
  service_account = "greeter"
  role_arn        = aws_iam_role.greeter.arn
}
```

```mermaid
flowchart LR
  P[Pod ของ greeter] -- 1. token อายุสั้น --> G[agent บนเครื่อง]
  G -- 2. ตรวจกับ EKS --> E[EKS Auth API]
  E -- 3. สิทธิ์ชั่วคราว --> P
  P --> S[Parameter Store]
```

SDK ของ AWS ทำให้เองทั้งหมด ไม่ต้องแก้โค้ดแอป และไม่มีอะไรใน YAML ที่บอกชื่อ role trust policy ใช้กับทุก cluster ได้เพราะบอกแค่ `pods.eks.amazonaws.com`

### IRSA: แบบเก่าที่ยังเจอทุกที่

| | Pod Identity | IRSA |
|---|---|---|
| ผูกที่ | AWS API | annotation บน ServiceAccount + trust policy |
| trust policy | เหมือนกันทุก role | ต้องใส่ชื่อ cluster, namespace, ServiceAccount |
| ใช้บน Fargate, Windows, นอก EKS | ไม่ได้ | Fargate และ cluster นอก EKS ได้ |
| ผิดแล้วเห็นอะไร | ไม่มี credential | `AccessDenied` |

**งานใหม่ใช้ Pod Identity** ส่วน IRSA ต้องอ่านออก เพราะ trust policy ผิดเป็นโจทย์ที่เจอบ่อย

### ลองบน kind ได้

IRSA ใช้ token มาตรฐานของ Kubernetes จึงดูของจริงได้โดยไม่ต้องมี AWS `token.sh` ขอ token แบบเดียวกับที่ Pod ได้ แล้ว `check.py` ทำหน้าที่แทน AWS: ตรวจลายเซ็นด้วย public key ของ cluster แล้วเทียบกับ trust policy

```console
$ ./identity/token.sh shop greeter
iss: https://kubernetes.default.svc.cluster.local
aud: ['sts.amazonaws.com']
sub: system:serviceaccount:shop:greeter
หมดอายุในอีก 599 วินาที
ผลลัพธ์: อนุญาต

$ ./identity/token.sh shop other
  ...
ผลลัพธ์: ไม่อนุญาต (AccessDenied)
  - sub: token มี ['system:serviceaccount:shop:other'] แต่ policy รับ ['system:serviceaccount:shop:greeter'] (StringEquals)
```

AWS ไม่เคยได้ความลับของ cluster เลย มีแค่ public key ที่ใครก็อ่านได้ เปิด [`check.py`](../../labs/eks/identity/check.py) ดู ใช้เวลา 5 นาทีแล้วคำว่า OIDC จะไม่ลึกลับอีก

## 2. Load balancer

```text
Ingress ของเรา ─ ingressClassName: alb ─> IngressClass ─> IngressClassParams (ตั้งค่า ALB)
```

Auto Mode มีตัวสร้าง load balancer ให้ แต่**ไม่สร้าง IngressClass ให้** ต้องใส่เอง บน kind ไม่มีตัวสร้าง จึงเห็นอาการเดียวกับตอนตั้งค่าผิด: สร้างสำเร็จแต่ไม่มี ADDRESS

```console
$ kubectl get ingress
NAME   CLASS   HOSTS   ADDRESS   PORTS   AGE
demo   alb     *                 80      20s
```

**Kubernetes ไม่ได้บอกว่าผิด** เพราะเก็บ object ได้แล้ว เป็นหน้าที่ของ controller ไล่ตามนี้

| ADDRESS ว่าง ให้ดู | คำสั่ง |
|---|---|
| ชื่อ class ตรงไหม | `kubectl get ingressclass` |
| controller บอกว่าอะไร | `kubectl describe ingress demo` |
| subnet มีป้ายไหม (ตอน 8.14) | `aws ec2 describe-subnets --filters Name=tag-key,Values=kubernetes.io/role/elb` |

มี ADDRESS แล้วแต่ได้ **503** คือ load balancer ยังไม่เห็น Pod ไหนพร้อม สาเหตุที่เจอบ่อยคือ health check ALB ถามที่ `/` แต่ `demo` ไม่มีหน้านั้น จึงได้ 404 และถือว่าเสียทุกตัว

```yaml
alb.ingress.kubernetes.io/healthcheck-path: /healthz
```

### อัปเดตแล้ว error ทั้งที่ readiness ผ่าน

Kubernetes คิดว่า Pod ใหม่พร้อมแล้วจึงปิดตัวเก่า แต่ ALB ยังตรวจตัวใหม่ไม่เสร็จ ช่วงนั้นไม่มีใครรับงาน label นี้บน namespace ทำให้ Pod ใหม่ยังไม่นับว่าพร้อมจน ALB เห็นว่าพร้อม

```yaml
eks.amazonaws.com/pod-readiness-gate-inject: enabled
```

มีผลกับ Pod ที่สร้างหลังใส่ label เท่านั้น ชื่อนี้เป็นของ Auto Mode ส่วนตัวที่ติดตั้งเองใช้ `elbv2.k8s.aws/pod-readiness-gate-inject` ใส่ผิดตัวจะไม่มี error

Ingress หนึ่งใบได้ ALB หนึ่งตัว ราว $18 ต่อเดือนก่อนค่า IP หลายแอปควรใช้ร่วมกันผ่าน `group` ใน IngressClassParams

## 3. Disk

```yaml
kind: StorageClass
provisioner: ebs.csi.eks.amazonaws.com
volumeBindingMode: WaitForFirstConsumer
```

Auto Mode ไม่สร้าง StorageClass ให้เช่นกัน เราเอาแอปชุดนี้ไปลงบน kind ซึ่งไม่มีตัวสร้าง EBS ได้ผลนี้

```console
$ kubectl get pvc
NAME           STATUS    VOLUME   CAPACITY   ACCESS MODES   STORAGECLASS
data-redis-0   Pending                                      auto-ebs
$ kubectl describe pvc data-redis-0
  Normal  ExternalProvisioning  persistentvolume-controller  Waiting for a volume to be created
  either by the external provisioner 'ebs.csi.eks.amazonaws.com' or manually by the system administrator.
```

ข้อความเป็น `Normal` ไม่ใช่ `Warning` แต่แปลว่า**ไม่มีใครรับงานนี้** พอเปลี่ยน StorageClass อย่างเดียวเป็นของ kind ทั้งชุดก็ทำงาน นี่คือสิ่งที่ Kubernetes ทำให้: แอปไม่ต้องรู้ว่าอยู่บน cloud ไหน

สามข้อที่ต้องจำ

1. **ชื่อ provisioner มีสองชื่อ** `ebs.csi.eks.amazonaws.com` ของ Auto Mode กับ `ebs.csi.aws.com` ที่ติดตั้งเอง ใช้ disk ร่วมกันไม่ได้
2. **EBS อยู่ใน AZ เดียว** Pod ที่ใช้ disk ใน AZ `a` ไปเปิดที่ `b` ไม่ได้ `WaitForFirstConsumer` ช่วยแค่ตอนสร้าง ถ้า AZ ล่ม ข้อมูลยังติดอยู่ที่นั่น
3. **`reclaimPolicy: Delete`** ลบ PVC คือลบข้อมูลจริง เหมาะกับ lab ของจริงใช้ `Retain` และมี snapshot

database หลักของระบบควรอยู่บน RDS (ตอน 6.8) ไม่ใช่ใน cluster

## 4. NetworkPolicy ต้องเปิดก่อน

policy จากตอน 8.8 `apply` บน EKS ได้เสมอ แต่ Auto Mode **ยังไม่บังคับใช้**จนกว่าจะมี ConfigMap นี้

```yaml
metadata: { name: amazon-vpc-cni, namespace: kube-system }
data: { enable-network-policy-controller: "true" }
```

ไม่มี error ใด ๆ ทุกคนคิดว่ากันแล้ว **พิสูจน์ด้วยการลองต่อจาก Pod ที่ไม่ควรต่อได้** เหมือนตอน 8.8 ทุกครั้งที่ขึ้น cluster ใหม่

## สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- **ทดสอบแล้วบน kind:** token กับ trust policy ทั้ง 6 กรณี, อาการ PVC และ Ingress ค้าง และแอปทั้งชุดทำงานเมื่อเปลี่ยน StorageClass
- **ยังไม่ได้ทดสอบ:** Pod Identity, ALB, readiness gate, EBS และ NetworkPolicy บน EKS จริง เขียนตามเอกสารของ EKS ยกเว้นชื่อ label ของ readiness gate ที่ไม่พบในเอกสาร แต่ตรงกันในไฟล์ของหลายโครงการที่เปิดเผยบน GitHub ตรวจซ้ำตอน 8.16

## แบบฝึก

ทำใน `labs/eks` หลัง `../k8s/up.sh`

1. ใส่ audience ผิด: `./identity/token.sh shop greeter identity/trust.json wrong` อธิบายว่า AWS กันอะไรด้วยการตรวจข้อนี้
2. **โจทย์ซ่อม:** role สามตัวนี้ผิดคนละแบบ หาให้เจอแล้วแก้
   - `./identity/token.sh shop greeter drills/trust-a.json`
   - `./identity/token.sh shop other drills/trust-b.json` ตั้งใจให้ทุก ServiceAccount ใน `shop` ใช้ได้
   - `./identity/token.sh default random drills/trust-c.json` ตัวนี้ "อนุญาต" แต่ร้ายที่สุด
3. **โจทย์ซ่อม:** `kubectl apply -f drills/pvc.yaml` บน EKS Auto Mode จะ `Pending` ตลอด ผิดสองจุด
4. **ทำให้พัง:** ลบ annotation `healthcheck-path` ออกจาก `shop/ingress.yaml` ผู้ใช้จะเห็นอะไร และ `kubectl get pods` จะบอกอะไร

<details><summary>เฉลย</summary>

1. token ที่ออกให้บริการอื่นเอามาใช้กับ AWS ไม่ได้ ถ้า token หลุดจากที่หนึ่งก็ไม่เปิดทุกประตู
2. `a` namespace ผิดเป็น `default` · `b` ใช้ `*` กับ `StringEquals` ซึ่งเทียบตรงตัว ต้องเป็น `StringLike` · `c` ไม่มีเงื่อนไข `sub` Pod ไหนใน cluster ก็สวม role นี้ได้
3. provisioner เป็นของตัวที่ติดตั้งเอง ต้องเป็น `ebs.csi.eks.amazonaws.com` และควรใช้ `WaitForFirstConsumer` แทน `Immediate` ไม่อย่างนั้น disk อาจเกิดคนละ AZ กับ Pod (`provisioner` แก้ไม่ได้ ต้องลบแล้วสร้างใหม่)
4. ผู้ใช้ได้ 503 หรือ 502 แม้ Pod จะเป็น `Running` ทุกตัว ถ้ามี readiness gate คอลัมน์ READINESS GATES ใน `-o wide` จะเป็น `0/1`
</details>

## เช็กความเข้าใจ

1. ทำไมไม่ใส่สิทธิ์ S3 ที่ role ของเครื่อง
2. PVC ค้างและ event เป็น `Normal` ทั้งหมด แปลว่าไม่มีอะไรผิดใช่ไหม
3. Ingress มี ADDRESS แล้วแต่เปิดเว็บได้ 503 ดูอะไร

<details><summary>เฉลย</summary>

1. ทุก Pod บนเครื่องได้สิทธิ์นั้นด้วย รวมตัวที่ถูกเจาะ
2. ไม่ แปลว่ายังไม่มีใครรับงาน ตรวจชื่อ provisioner
3. health check path กับ port ของ target group แล้วค่อยดู security group
</details>

## อ่านต่อ

- [EKS Pod Identity](https://docs.aws.amazon.com/eks/latest/userguide/pod-identities.html) · [ALB ใน Auto Mode](https://docs.aws.amazon.com/eks/latest/userguide/auto-configure-alb.html) · [StorageClass ใน Auto Mode](https://docs.aws.amazon.com/eks/latest/userguide/create-storage-class.html)

[← 8.14](14-eks.md) · [ถัดไป: ขึ้นของจริงหนึ่งวันแล้วลบ →](16-eks-day.md)
