# 8.14 สร้าง EKS ด้วย Terraform

**จบตอนนี้ทำได้:** อ่านและแก้ Terraform ของ EKS ได้ทุกบล็อก เลือกระหว่าง Auto Mode กับ node group กำหนดว่าใครเข้า cluster ได้ และวางแผนอัปเกรดก่อนที่ค่าใช้จ่ายจะขึ้น 6 เท่า

**เวลา:** ประมาณ 3 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [7.5](../iac/5-modules.md), [8.11](11-operate.md), [8.13](13-ecr.md) · **ค่าใช้จ่าย:** ไม่มี ตอนนี้ยังไม่ apply กับ AWS จริง

## 1. ใครดูแลอะไร

| งาน | kubeadm | EKS + node group | EKS Auto Mode |
|---|---|---|---|
| API server, etcd และสำรอง | เรา | AWS | AWS |
| เลือกขนาดและจำนวนเครื่อง | เรา | เรา | **AWS** |
| patch ระบบปฏิบัติการของเครื่อง | เรา | เรากดเริ่ม | **AWS** เปลี่ยนเครื่องใหม่ภายใน 21 วัน |
| network, disk, load balancer controller | เรา | เราติดตั้งและอัปเกรด | **AWS** |
| กดอัปเกรด Kubernetes | เรา | เรา | เรา |
| `requests`, probe, PDB, ข้อมูลใน volume | เรา | เรา | **เรา** |

แถวสุดท้ายไม่เปลี่ยนเลย ทุกอย่างในตอน 8.1–8.11 ยังเป็นงานของเรา

## 2. ภาพรวมของ lab

```mermaid
flowchart TB
  U[ผู้ใช้] --> L[load balancer<br/>public subnet]
  L --> P[Pod<br/>private subnet]
  P --> N[NAT Gateway<br/>public subnet]
  N --> E[ECR และ AWS API]
  A[API server<br/>AWS ดูแล] --- P
  D[คุณ] -- เฉพาะ IP ที่อนุญาต --> A
```

ไฟล์อยู่ใน [`labs/eks/infra`](../../labs/eks/infra/cluster.tf) ใช้ module network เดิมจากบทที่ 7

| ไฟล์ | มีอะไร |
|---|---|
| `network.tf` | module เดิม + ป้ายของ subnet + NAT |
| `cluster.tf` | role สองตัว และ cluster |
| `access.tf` | ใครเข้าได้ และสิทธิ์ของ Pod (ตอน 8.15) |
| `registry.tf` | ECR จากตอน 8.13 |

## 3. ห้าจุดที่ผิดแล้วเสียเวลาเป็นชั่วโมง

**หนึ่ง: ป้ายของ subnet** EKS หาที่วาง load balancer จากป้าย ไม่มีป้าย Ingress จะค้างโดยไม่มี ADDRESS

```hcl
public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
```

เราเขียนรอบแรกด้วย `aws_ec2_tag` แปะป้ายจากนอก module รอบแรกผ่าน แต่ plan รอบสองเป็นแบบนี้

```console
  # module.network.aws_subnet.public["ap-southeast-1a"] will be updated in-place
          - "kubernetes.io/role/elb" = "1" -> null
```

สองทรัพยากรแย่งกันดูแล tag ของ subnet เดียว `apply` ครั้งถัดไปจะ**ถอดป้ายออกเงียบ ๆ** แล้ว Ingress ใบใหม่สร้างไม่ได้ทั้งที่ของเดิมยังอยู่ จึงต้องส่งผ่าน module **หลัง apply ให้ plan ซ้ำเสมอ ต้องได้ No changes**

**สอง: สามสวิตช์ของ Auto Mode** ต้องเปิดพร้อมกัน

```hcl
bootstrap_self_managed_addons = false
compute_config            { enabled = true ... }
kubernetes_network_config { elastic_load_balancing { enabled = true } }
storage_config            { block_storage { enabled = true } }
```

**สาม: role คนละตัว** role ของ cluster ใช้สร้างเครื่อง, disk, load balancer (5 policy) role ของเครื่องใช้เข้าร่วม cluster กับดึง image เท่านั้น (2 policy) ไม่มีตัวไหนเป็นที่ใส่สิทธิ์ของแอป

**สี่: API server เปิดให้ทั้งโลกเป็นค่าเริ่มต้น** ถึงต้อง login ก็ไม่ควรเปิด lab จึงปฏิเสธตั้งแต่ plan

```hcl
public_access_cidrs = var.allowed_cidrs   # ใส่ 0.0.0.0/0 แล้ว validation ไม่ผ่าน
```

**ห้า: ลำดับการลบ** `depends_on` ทำให้ role และทางออกอินเทอร์เน็ตอยู่จน cluster ถูกลบเสร็จ ไม่อย่างนั้น EKS ไม่มีสิทธิ์ลบเครื่องของตัวเอง แล้ว VPC ก็ลบไม่ได้ต่อ

## 4. Auto Mode หรือ node group

| | Auto Mode | node group |
|---|---|---|
| เครื่องมาเมื่อ | มี Pod รอ | เราตั้งจำนวน หรือติดตั้งตัวขยายเพิ่ม |
| ค่าเพิ่ม | ราว 12% ของราคาเครื่อง | ไม่มี |
| เข้าเครื่องด้วย SSH | ไม่ได้ | ได้ |
| ใช้ AMI ของตัวเอง | ไม่ได้ | ได้ |
| เครื่องเล็กสุดของกลุ่มที่ให้มา | ตระกูล C, M, R รุ่น 5 ขึ้นไป | อะไรก็ได้ เช่น `t3.medium` |

[`labs/eks/nodegroup`](../../labs/eks/nodegroup/main.tf) คือสิ่งที่ Auto Mode ทำให้ เขียนออกมาเอง: role, launch template, node group, ส่วนเสริม 5 ตัว และยังขาด load balancer controller ที่ต้องลงด้วย Helm อ่านคู่กันแล้วจะรู้ว่า 12% ซื้ออะไร

**เริ่มด้วย Auto Mode** เปลี่ยนเป็น node group เมื่อมีเหตุผลชัด เช่น ต้องติดตั้งโปรแกรมลงเครื่อง หรือเครื่องเยอะจน 12% แพงกว่าคนดูแล

จำนวน Pod ต่อเครื่องมีเพดานจาก IP ของเครื่อง ไม่ใช่แค่ CPU: `t3.medium` แบบปกติได้ 17 Pod (3 การ์ดเครือข่าย × 5 IP + 2) รวม Pod ของระบบแล้ว ใครเห็น `Too many pods` ทั้งที่ CPU ว่างให้นึกถึงข้อนี้

### คุมจำนวนเครื่อง

กลุ่มเครื่อง `general-purpose` ที่ EKS ให้มา**ไม่มีเพดาน** ตั้ง `replicas` ผิดเป็น 1000 ก็ซื้อเครื่องให้ครบ [`platform/nodepool.yaml`](../../labs/eks/platform/nodepool.yaml) สร้างกลุ่มที่มีเพดานและใช้ Spot

```yaml
spec:
  weight: 10                        # ลองกลุ่มนี้ก่อน
  limits: { cpu: "8", memory: 32Gi }
```

เต็มเพดานแล้ว Pod ที่เหลือจะไปกลุ่ม `general-purpose` ต่อ ถ้าต้องการเพดานจริงต้องปิดกลุ่มนั้นด้วย

## 5. ใครเข้า cluster ได้

สิทธิ์ผ่านสองด่าน: IAM ยืนยันว่า*คุณคือใคร* แล้ว **access entry** บอกว่า*คนนี้ทำอะไรใน Kubernetes ได้*

```hcl
resource "aws_eks_access_policy_association" "viewer" {
  policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"
  access_scope {
    type       = "namespace"
    namespaces = ["shop"]
  }
}
```

- เป็น Admin ของบัญชี AWS **ไม่ได้แปลว่าเข้า cluster ได้** ไม่มี access entry จะได้ `You must be logged in to the server`
- คนสร้าง cluster เป็น admin ให้อัตโนมัติ ถ้า CI เป็นคนสร้าง CI จะเป็น admin ส่วนคุณเข้าไม่ได้ ต้องเพิ่ม entry ของทีมไว้ในโค้ดตั้งแต่แรก
- บทความเก่าใช้ ConfigMap ชื่อ `aws-auth` แก้ผิดบรรทัดเดียวทุกคนหลุดพร้อมกัน cluster ใหม่ใช้ `authentication_mode = "API"`

## 6. เวอร์ชันมีวันหมดอายุ และมีราคา

| ช่วง | นาน | ค่า cluster |
|---|---|---|
| standard support | 14 เดือน | $0.10 ต่อชั่วโมง |
| extended support | 12 เดือนถัดไป | **$0.60** ต่อชั่วโมง |
| หลังจากนั้น | | AWS อัปเกรดให้เอง ย้อนกลับไม่ได้ |

ค่าเริ่มต้นของ EKS คือเข้า extended เองเมื่อหมด standard ลืมหนึ่ง cluster จ่ายเพิ่ม $365 ต่อเดือน lab ตั้งไว้ตรงข้าม

```hcl
upgrade_policy { support_type = "STANDARD" }
```

แปลว่าหมดเวลาแล้ว AWS อัปเกรดให้แม้เรายังไม่พร้อม เลือกแบบไหนก็ต้อง**อัปเกรดเองก่อนถึงวันนั้น** ณ วันที่ 2 ม.ค. 2027 รุ่นที่อยู่ใน standard คือ 1.35–1.37

ลำดับอัปเกรด: อ่าน API ที่ถูกถอด (ตอน 8.11) → ลอง cluster ทดสอบ → control plane ทีละหนึ่งรุ่น → เครื่อง → ส่วนเสริม ผิดพลาดย้อนได้หนึ่งรุ่น**ภายใน 7 วัน** โดย control plane ย้อน แต่เครื่องและแอปเราต้องจัดการเอง ([เอกสาร](https://docs.aws.amazon.com/eks/latest/userguide/rollback-cluster.html))

## 7. ตรวจโดยไม่มีบัญชี AWS

```console
$ cd labs/eks/infra
$ terraform init -backend=false
$ terraform test
tests/plan.tftest.hcl... in progress
  run "auto_mode_is_complete"... pass
  run "api_server_is_not_open_to_everyone"... pass
  run "no_surprise_bill"... pass
  run "registry_keeps_releases"... pass
tests/plan.tftest.hcl... tearing down
tests/plan.tftest.hcl... pass

Success! 4 passed, 0 failed.
```

## สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- **ทดสอบแล้ว:** `terraform test` ทั้งสองแบบ, สร้างและลบ 31 อย่างกับ AWS จำลอง, plan ซ้ำแล้วป้ายไม่หลุด และ NodePool ผ่าน schema จริงของ Karpenter
- **ยังไม่ได้ทดสอบ:** EKS จริง AWS จำลองไม่เปิด cluster ให้ใช้ และไม่รองรับ access entry กับ Pod Identity สองส่วนนี้ผ่านแค่ provider จำลองของ Terraform ตัวเลขเวลา 14, 12 เดือน และ 7 วันมาจากเอกสาร

## แบบฝึก

1. รัน `terraform test` แล้วลบ `upgrade_policy` ทั้งบล็อก ข้อไหนตก
2. เพิ่ม access entry ให้ role ของคุณเป็น admin ทั้ง cluster (`AmazonEKSClusterAdminPolicy`, scope `cluster`) แล้วเขียน test หนึ่งข้อ
3. คำนวณ: cluster 1.35 สามตัว หมด standard ไปแล้ว 4 เดือน จ่ายเพิ่มไปเท่าไร
4. **ทำให้พัง:** เปลี่ยน `block_storage` เป็น `enabled = false` รัน test แล้วอธิบายว่าถ้าขึ้นจริงจะเกิดอะไร
5. **โจทย์ซ่อม (บนกระดาษ):** CI สร้าง cluster สำเร็จ คุณใช้ `aws eks update-kubeconfig` ได้ แต่ `kubectl get nodes` บอกว่าต้อง login คุณเป็น AdministratorAccess ของบัญชี แก้อย่างไร

<details><summary>เฉลยข้อ 1, 3, 4, 5</summary>

1. `no_surprise_bill`
3. 3 × 4 × $365 = ราว $4,380
4. `auto_mode_is_complete` ตก ของจริง AWS จะปฏิเสธ เพราะสามส่วนต้องเปิดหรือปิดพร้อมกัน
5. IAM admin ไม่ได้ให้สิทธิ์ใน Kubernetes ผู้สร้างคือ role ของ CI เพิ่ม access entry ของ role คุณผ่านโค้ดแล้วให้ CI apply คุณเรียก API ของ EKS ได้อยู่แล้ว กรณีเร่งด่วนจึงสร้าง entry ด้วย `aws eks create-access-entry` ได้ แต่ต้องกลับมาใส่ในโค้ด
</details>

## เช็กความเข้าใจ

1. ใช้ Auto Mode แล้ว ยังต้องตั้ง `requests` ไหม
2. ทำไม plan ซ้ำหลัง apply จึงสำคัญ
3. ตั้ง `STANDARD` กับ `EXTENDED` ต่างกันตอนไหน

<details><summary>เฉลย</summary>

1. ต้อง Auto Mode เลือกเครื่องจาก `requests` ตั้งสูงไปก็ซื้อเครื่องเกิน
2. จับของที่แย่งกันดูแล เช่นป้าย subnet ที่จะหายในรอบถัดไป
3. ตอนหมด standard support: `STANDARD` ถูกอัปเกรดให้เอง `EXTENDED` อยู่รุ่นเดิมแต่จ่าย 6 เท่า
</details>

## อ่านต่อ

- [EKS Auto Mode](https://docs.aws.amazon.com/eks/latest/userguide/automode.html) · [Access entries](https://docs.aws.amazon.com/eks/latest/userguide/access-entries.html) · [Kubernetes versions on EKS](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html)

[← 8.13](13-ecr.md) · [ถัดไป: สิทธิ์ของ Pod, load balancer, disk →](15-eks-apps.md)
