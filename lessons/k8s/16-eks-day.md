# 8.16 ขึ้น EKS จริงหนึ่งวัน แล้วลบ

**จบตอนนี้ทำได้:** เปิด EKS จริงจากโค้ด ตรวจทีละข้อด้วยหลักฐาน จำลองเครื่องหาย แล้วลบจนพิสูจน์ได้ว่าไม่มีอะไรเสียเงินค้าง

**เวลา:** 2 ชั่วโมงติดกัน ห้ามแบ่งวัน · **ต้องรู้ก่อน:** [6.1](../aws/1-fundamentals.md), [8.12](12-aws-choices.md)–[8.15](15-eks-apps.md)

> **ตอนนี้เสียเงินจริง ราวชั่วโมงละ $0.42** ทำ 2 ชั่วโมงไม่ถึง $1 แต่ลืมลบทั้งเดือนคือ $309 ถ้าวันนี้มีเวลาไม่ถึง 3 ชั่วโมง อย่าเพิ่งเริ่ม

> **บอกตรง ๆ:** ผู้เขียนยังไม่ได้รันตอนนี้บน AWS จริง ตรวจกับ AWS จำลองและ kind เท่านั้น ผลที่ควรเห็นเขียนจากเอกสาร ถ้าของจริงไม่ตรงให้เชื่อของจริง แล้วจดไว้ในแบบบันทึกท้ายตอน

## 1. ก่อนเริ่ม

- [ ] ทำแบบฝึก 8.12–8.15 ครบ วันจริงไม่ใช่เวลาเรียนของใหม่
- [ ] ตั้ง AWS Budgets แล้ว (ตอน 6.1) ค่าใช้จ่ายแสดงช้าหลายชั่วโมง จึงเป็นตาข่าย ไม่ใช่เบรก
- [ ] Free plan ใช้ไม่ได้ทุกบริการ เปิดหน้า EKS ใน console ดูก่อนว่าสร้างได้
- [ ] `aws login` แล้ว และ **ไม่ได้** `source ../terraform/env.sh` ใน terminal นี้
- [ ] ตั้งนาฬิกาปลุกอีก 2 ชั่วโมงชื่อ "ลบ EKS"

```console
$ ./cost/cost.py day 2
  ...
EKS Auto Mode 2 เครื่อง เปิด 2 ชั่วโมง
  $  0.20  cluster
  $  0.35  เครื่อง c6a.large x2
  $  0.04  ค่าดูแลของ Auto Mode
  $  0.07  load balancer
  $  0.13  NAT Gateway
  $  0.05  disk
  $  0.85  รวม  (ลืมปิดทั้งเดือน $309)
```

## 2. เปิด

```bash
cd labs/eks
./up.sh
```

script ถามยืนยันพร้อมบอกบัญชีและ IP ก่อนเริ่มเสียเงิน จากนั้น Terraform ให้ดู plan อีกครั้ง เผื่อเวลาราว 20–30 นาที ส่วนที่นานคือ cluster ระหว่างรอ อ่าน [`up.sh`](../../labs/eks/up.sh) ให้เข้าใจทั้งสามช่วง

## 3. ตรวจแปดข้อ

ทำเรียงกัน จดผลจริงทุกข้อ

| # | คำสั่ง | ควรเห็น | ถ้าไม่ ดู |
|---|---|---|---|
| 1 | `kubectl get nodes -o wide` | เครื่อง Bottlerocket ที่ Auto Mode เปิดเอง | `kubectl get nodeclaim` |
| 2 | `kubectl -n shop get pvc` | `Bound` | ตอน 8.15 ข้อ 3 |
| 3 | `curl http://<ที่อยู่>/version` | `{"version":"1"}` | ตอน 8.15 ข้อ 2 |
| 4 | `kubectl -n shop logs job/greeter` | ชื่อ role, `สวัสดีจาก Parameter Store`, `AccessDenied` | association และชื่อ ServiceAccount |
| 5 | `kubectl -n shop get pods -o wide` | READINESS GATES `1/1` | label ของ namespace |
| 6 | สวม role viewer แล้ว `get pods` ใน `shop` กับ `default` | ได้ และ `Forbidden` | access entry |
| 7 | `terraform -chdir=infra plan -var ...` ด้วย IP เดิม | `No changes` | ใครแก้มือ |
| 8 | เปิดเว็บจากมือถือที่ไม่ใช้ Wi-Fi เดียวกัน | เปิดไม่ได้ | `inboundCIDRs` |

ข้อ 4 สำคัญที่สุด: Pod อ่านได้หนึ่ง parameter และถูกปฏิเสธตัวอื่น โดยไม่มี key อยู่ที่ไหนเลย บรรทัด `AccessDenied` คือ**หลักฐานว่าสิทธิ์แคบจริง**

ข้อ 6 ทำแบบนี้

```bash
role="$(terraform -chdir=infra output -raw viewer_role_arn)"
aws eks update-kubeconfig --name lean-devops-eks --alias viewer --role-arn "$role"
kubectl --context viewer -n shop get pods      # ได้
kubectl --context viewer -n default get pods   # Forbidden
kubectl config use-context lean-devops-eks
```

## 4. ทำให้เครื่องหาย

เปิดอีก terminal ยิงไว้ตลอด แล้วลบเครื่องหนึ่ง

```bash
while true; do curl -s -o /dev/null -m 3 -w '%{http_code}\n' "http://<ที่อยู่>/healthz"; sleep 0.5; done | tee hits.log
```

```bash
kubectl get nodes
kubectl delete node <เครื่องที่มี demo อยู่>
kubectl get nodes -w
```

บันทึกสามตัวเลข: request ที่พลาด, เวลาจนเครื่องใหม่ `Ready`, เวลาจน `demo` ครบ 3 ตัว ถ้าเครื่องนั้นมี Redis อยู่ด้วยจะนานกว่า เพราะ disk ต้องย้ายตามไปใน AZ เดิม

## 5. ลบ

```bash
./down.sh
```

ลำดับใน script มีเหตุผล

1. **ลบ Ingress และ PVC ก่อน** Terraform ไม่รู้จัก load balancer กับ EBS ที่ Kubernetes สร้าง ลบ cluster ไปก่อนแล้ว EBS จะค้างและเก็บเงินต่อ ส่วนของที่ค้างใน VPC ทำให้ลบ VPC ไม่ได้
2. **ติดต่อ cluster ไม่ได้ให้หยุด** ไม่ข้าม ส่วนใหญ่คือ IP ของคุณเปลี่ยน
3. **`terraform destroy`** ราว 15 นาที
4. **ถาม AWS เองว่าเหลืออะไร** `Destroy complete!` แปลว่าของที่ Terraform รู้จักหมดแล้ว ไม่ได้แปลว่าหมดทุกอย่าง

```console
$ ./leftovers.sh
ตรวจ ap-southeast-1
EKS cluster      ไม่มี
EC2              ไม่มี
load balancer    ไม่มี
NAT Gateway      ไม่มี
Elastic IP       ไม่มี
EBS              ไม่มี
ECR              ไม่มี

เกลี้ยงแล้ว พรุ่งนี้เปิด Billing ดูซ้ำอีกครั้ง
```

script นี้อ่านอย่างเดียวและเห็นของทั้ง region ถ้าเจอของที่ไม่ใช่ของ lab อย่าเพิ่งลบ

### ลบไม่ผ่าน

| อาการ | สาเหตุ | แก้ |
|---|---|---|
| ค้างที่ลบ subnet หรือ VPC `DependencyViolation` | load balancer หรือ security group ที่ Kubernetes สร้างยังอยู่ | ดู `aws ec2 describe-network-interfaces --filters Name=vpc-id,Values=<vpc>` ช่อง Description บอกเจ้าของ |
| เจอ EBS หลังลบ cluster | ลบ cluster ก่อน PVC | ตรวจ tag ว่าเป็นของ lab แล้ว `aws ec2 delete-volume` |
| เจอ NAT หรือ Elastic IP | destroy หยุดกลางทาง | รัน `terraform destroy` ซ้ำ |

## 6. แบบบันทึก

ใส่ใน README ของ portfolio **ผลที่ไม่ตรงกับบทเรียนมีค่ากว่าผลที่ตรง**

```markdown
## EKS หนึ่งวัน (วันที่ ...)
- เวลาสร้าง / ลบ: ... / ... นาที
- ตรวจผ่าน: .../8  ข้อที่ไม่ผ่านและสาเหตุ: ...
- เครื่องหาย: พลาด ... จาก ... request, กลับมาครบใน ... วินาที
- ค่าใช้จ่ายจริงจาก Billing วันถัดมา: $... (คาดไว้ $...)
- สิ่งที่จะทำต่างไปถ้าเป็นระบบจริง: ...
```

## สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- **ทดสอบแล้ว:** `leftovers.sh` กับ AWS จำลอง ทั้งตอนว่าง ตอนมีของครบ ตอนลบแล้ว และตอนถามไม่ได้ (ต้องไม่บอกว่าเกลี้ยง) รวมถึงไฟล์ทุกชุดที่ `up.sh` ใช้
- **ยังไม่ได้ทดสอบ:** `up.sh` และ `down.sh` ทั้งเส้นทาง เวลาที่ใช้ และผลทั้งแปดข้อ

## แบบฝึก

1. ทำทั้งตอนให้จบในวันเดียว แล้วส่งแบบบันทึก
2. วันถัดมาเปิด Billing แยกตามบริการ เทียบกับ `cost.py` ต่างกันเพราะอะไร
3. **โจทย์ซ่อม (บนกระดาษ):** เพื่อนรัน `terraform destroy` ตรง ๆ โดยไม่ลบ Ingress กับ PVC เขียนลำดับสิ่งที่จะเจอ

<details><summary>เฉลยข้อ 3</summary>

cluster ถูกลบก่อน Auto Mode ลบเครื่องและ load balancer ของมันให้ แต่ **EBS ของ Redis ไม่ถูกลบ** ไม่มี error ใด ๆ และเก็บเงินต่อไปเรื่อย ๆ ถ้าใช้ load balancer controller ที่ติดตั้งเอง load balancer จะค้างด้วย แล้ว destroy จะค้างที่ VPC ([เอกสาร](https://docs.aws.amazon.com/eks/latest/userguide/auto-disable.html))
</details>

## เช็กความเข้าใจ

1. `Destroy complete!` แล้วทำไมยังต้องตรวจ
2. ทำไมข้อ 4 ต้องมีบรรทัด `AccessDenied`
3. Budgets ตั้งไว้ $5 แล้ว ลืมปิดได้ใช่ไหม

<details><summary>เฉลย</summary>

1. Terraform รู้จักเฉพาะของที่ตัวเองสร้าง ของที่ Kubernetes สร้างอยู่นอกสายตา
2. อ่านได้อย่างเดียวไม่พิสูจน์ว่าสิทธิ์แคบ role ที่เป็น admin ก็อ่านได้เหมือนกัน
3. ไม่ แจ้งเตือนช้าหลายชั่วโมง และไม่ได้ปิดอะไรให้
</details>

[← 8.15](15-eks-apps.md) · [กลับหน้าบท 8](../08-kubernetes.md)
