# 8.12 เลือกที่รัน container บน AWS และค่าใช้จ่าย

**จบตอนนี้ทำได้:** บอกได้ว่างานแบบไหนใช้ ECS แบบไหนใช้ EKS พร้อมตัวเลขค่าใช้จ่าย และอ่านไฟล์ ECS ออกจากความรู้ Kubernetes ที่มี

**เวลา:** ประมาณ 2 ชั่วโมง · **ต้องรู้ก่อน:** [8.7](7-scheduling.md), [6.9](../aws/9-load-balancing.md) · **ค่าใช้จ่าย:** ไม่มี ทำในเครื่องทั้งหมด

ตอน 8.12–8.16 ย้ายความรู้จาก kind ขึ้น AWS สี่ตอนแรกไม่แตะบัญชีจริง ตอนสุดท้ายเปิดของจริงครั้งเดียวแล้วลบ

## 1. สองคำถาม ไม่ใช่คำถามเดียว

คนมักถามว่า "ECS หรือ EKS หรือ Fargate" แต่สามคำนี้อยู่คนละชั้น

| คำถาม | ตัวเลือก |
|---|---|
| **ใครสั่งงาน container** | **ECS** ของ AWS เอง · **EKS** คือ Kubernetes ที่ AWS ดูแล control plane ให้ |
| **container รันบนอะไร** | **Fargate** ไม่เห็นเครื่อง จ่ายตามขนาด container · **EC2** เห็นเครื่อง จ่ายทั้งเครื่อง |

ระหว่างสองแบบหลังมีแบบที่ AWS ดูแลเครื่อง EC2 ให้: ฝั่ง EKS คือ **Auto Mode** ฝั่ง ECS คือ **Managed Instances** ส่วน EKS บน Fargate ยังมี แต่ AWS แนะนำ Auto Mode แทนแล้ว ([คู่มือเลือกบริการของ AWS](https://docs.aws.amazon.com/decision-guides/latest/decision-guides/choosing-aws-container-service.html))

## 2. อ่าน ECS จากความรู้ Kubernetes

| Kubernetes | ECS | ต่างกันตรงไหน |
|---|---|---|
| Pod template | task definition | แก้แล้วได้เลขเวอร์ชันใหม่ ของเดิมไม่หาย |
| Pod | task | ได้ IP ของตัวเองเหมือนกัน |
| Deployment + Service | service | รวมเป็นตัวเดียว และผูก load balancer ตรงนี้ |
| ServiceAccount + Pod Identity | `task_role_arn` | บรรทัดเดียว |
| สิทธิ์ของ node ตอนดึง image | `execution_role_arn` | **คนละตัวกับสิทธิ์ของแอป** สลับกันบ่อยมาก |
| `kubectl rollout undo` | circuit breaker | ECS ย้อนกลับเองได้ Kubernetes แค่หยุดรอ |
| ConfigMap, CRD, NetworkPolicy, Helm | ไม่มี | ใช้บริการอื่นของ AWS แทน |

เปิด [`labs/eks/ecs/main.tf`](../../labs/eks/ecs/main.tf) แล้วหาทุกแถวในตารางให้เจอ ไฟล์เดียวจบ ไม่มีไฟล์ YAML อีกชุด สร้าง 28 อย่าง

```hcl
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }
```

task ในไฟล์นี้มี public IP เพื่อดึง image โดยไม่ต้องจ่ายค่า NAT แต่ security group รับเฉพาะจาก load balancer คนนอกจึงยิงตรงไม่ได้

## 3. ค่าใช้จ่าย

```console
$ cd labs/eks
$ ./cost/cost.py month
ราคา ap-southeast-1 (สิงคโปร์) ตรวจเมื่อ 2027-01-02  USD ก่อนภาษี

เปิดตลอดเดือน

  แอป  ECS Fargate  EKS จอง 0.25 vCPU  EKS จอง 0.1 vCPU
    2          $55               $309              $309
   10         $175               $309              $309
   20         $324               $472              $309
   40         $622               $717              $472
   80       $1,217             $1,289              $717
  160       $2,409             $2,352            $1,289

ปล่อยให้ Kubernetes หมด standard support: เพิ่มเดือนละ $365 ต่อ cluster
```

อ่านได้สามเรื่อง

1. **EKS มีค่าเริ่มต้นราว $309 ต่อเดือน** ก่อนรันแอปตัวแรก: cluster, เครื่องสำรอง 2 ตัว, NAT และ load balancer
2. **จำนวนแอปมากไม่ได้ทำให้ EKS ถูกกว่าเอง** ถ้าจองเท่ากัน ราคาใกล้กันมากแม้มี 160 ตัว
3. **EKS ถูกกว่าเมื่อแอปตัวเล็กและจัดลงเครื่องได้แน่น** Fargate เล็กสุดคือ 0.25 vCPU แอปที่ใช้แค่ 0.1 ก็จ่าย 0.25 นี่คือเหตุผลที่ `requests` ในตอน 8.7 มีผลเป็นเงิน

ตัวเลขมาจาก[รายการราคาของ AWS](https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/index.json) และสมมติว่าใช้พื้นที่เครื่องได้ 75% ไม่รวม log, ข้อมูลที่ส่ง, ส่วนลดจากการจองล่วงหน้า และ**เวลาของคน** ซึ่งมักแพงกว่าทั้งหมดนี้ แก้สมมติฐานได้ที่หัวไฟล์ [`cost.py`](../../labs/eks/cost/cost.py)

## 4. เลือกอย่างไร

ถามตามลำดับ ตอบ "ใช่" ข้อไหนหยุดที่ข้อนั้น

1. **รันเป็นครั้งคราว จบใน 15 นาที** → AWS Lambda
2. **ทีมมี Kubernetes อยู่แล้ว หรือต้องรันเหมือนกันหลายที่** ทั้ง AWS, cloud อื่น และในบริษัท → EKS
3. **ต้องใช้ของใน Kubernetes จริง ๆ** เช่น operator, Helm chart ของผู้ขาย, GitOps ของบทที่ 9 → EKS
4. **มีหลายสิบแอปเล็ก และมีคนดูแล cluster** → EKS
5. **นอกนั้น** → ECS บน Fargate

"อยากได้ประสบการณ์ EKS" ไม่ใช่เหตุผลของบริษัท แต่เป็นเหตุผลที่ดีของการเรียน ฝึกบน kind แล้วขึ้นจริงหนึ่งวันพอ

## สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- **ทดสอบแล้ว:** ไฟล์ ECS สร้างและลบครบ 28 อย่างกับ AWS จำลอง และตัวเลขค่าใช้จ่ายคำนวณจากราคาที่ดึงวันที่ 2 ม.ค. 2027
- **ยังไม่ได้ทดสอบ:** ECS บน AWS จริง AWS จำลองไม่ได้เปิด container จึงยังไม่ยืนยันว่าแอปตอบจริงและ circuit breaker ทำงาน

## แบบฝึก

1. เปิด `cost.py` เปลี่ยน `USABLE` เป็น 0.5 (จัดลงเครื่องได้ไม่แน่น) แล้วดูว่าคำตอบเปลี่ยนที่แอปกี่ตัว
2. เขียนหนึ่งหน้าแนะนำหัวหน้าว่าทีม 4 คน 6 แอป ควรใช้อะไร ใส่ตัวเลขและข้อเสียของสิ่งที่เลือกอย่างน้อยสองข้อ
3. **โจทย์ซ่อม (บนกระดาษ):** ใน `ecs/main.tf` ถ้าเปลี่ยน `assign_public_ip` เป็น `false` โดยไม่แก้อย่างอื่น จะเกิดอะไร
4. **โจทย์ซ่อม (บนกระดาษ):** แอปอ่าน S3 ได้ `AccessDenied` ทั้งที่เพิ่มสิทธิ์ S3 ใน role ชื่อ `execution` แล้ว เพราะอะไร

<details><summary>เฉลยข้อ 1, 3, 4</summary>

1. แบบจอง 0.1 vCPU เดิม EKS เริ่มถูกกว่าที่ราว 20 ตัว กลายเป็นราว 40 ตัว ส่วนแบบ 0.25 แพงกว่าทุกแถว **จัดลงเครื่องได้แน่นแค่ไหนสำคัญกว่าจำนวนแอป**
3. task ค้างและปิดเองวนไป เพราะดึง image จาก ECR ไม่ได้ ไม่มี public IP ก็ออกทาง internet gateway ไม่ได้ ทางแก้คือใส่กลับ หรือย้ายไป private subnet ที่มี NAT หรือ VPC endpoint
4. `execution_role_arn` ใช้ตอน ECS เปิด container เท่านั้น แอปใช้ `task_role_arn` ต้องสร้าง role อีกตัวแล้วใส่ตรงนั้น
</details>

## เช็กความเข้าใจ

1. Fargate กับ EKS เลือกอย่างใดอย่างหนึ่งใช่ไหม
2. แอป 6 ตัว ทีม 4 คน ไม่มีใครรู้ Kubernetes ใช้อะไร
3. ทำไมแอป 160 ตัวที่จอง 0.25 vCPU บน EKS จึงแทบไม่ถูกกว่า ECS

<details><summary>เฉลย</summary>

1. ไม่ คนละชั้น EKS ตอบว่าใครสั่งงาน Fargate ตอบว่ารันบนอะไร
2. ECS บน Fargate ถูกกว่าราว $190 ต่อเดือน และไม่ต้องอัปเกรด cluster
3. ต้องซื้อเครื่องเพิ่มตามที่จอง ราคาต่อ vCPU ของเครื่องรวมพื้นที่ว่างแล้วใกล้กับ Fargate จะถูกกว่าต้องลดสิ่งที่จองให้ใกล้ของจริง
</details>

## อ่านต่อ

- [Choosing an AWS container service](https://docs.aws.amazon.com/decision-guides/latest/decision-guides/choosing-aws-container-service.html) · [ECS Developer Guide](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/Welcome.html)

[← 8.11](11-operate.md) · [ถัดไป: เก็บ image ใน ECR →](13-ecr.md)
