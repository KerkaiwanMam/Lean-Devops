# บทที่ 6: Cloud (AWS)

**เป้าหมาย:** ออกแบบ network และสิทธิ์บน AWS เอง รันแอปหลายเครื่องที่เครื่องหนึ่งล่มแล้วยังใช้ได้ กู้ข้อมูลที่ถูกลบได้ และไม่โดนบิลที่ไม่ได้ตั้งใจ

แผนนี้ใช้ AWS เพราะ [roadmap.sh](https://roadmap.sh/devops/how-to-become-devops-engineer) แนะนำให้ผู้เริ่มต้นใช้ โดยให้เหตุผลว่ามีผู้ใช้มากที่สุด ถ้าที่ทำงานใช้ Azure หรือ Google Cloud แนวคิดเหมือนกัน ต่างที่ชื่อ

ศัพท์ทุกคำเปิดดูได้ที่ [พจนานุกรมศัพท์](../GLOSSARY.md#aws)

## ภาพรวมสิ่งที่จะสร้าง

```mermaid
flowchart LR
  subgraph one[ส่วนแรก]
    U[เรา] --> E[EC2 หนึ่งเครื่อง]
  end
  subgraph two[ส่วนที่สอง]
    V[ผู้ใช้] --> L[Load balancer]
    L --> A[EC2 ใน AZ a]
    L --> B[EC2 ใน AZ b]
    A --> D[(Database, S3)]
    B --> D
  end
  E -. "เครื่องล่ม = ระบบล่ม" .-> L
```

## บทย่อย

**ส่วนแรก: แกนหลัก** (20 ชั่วโมง)

| ตอน | เรียนแล้วทำอะไรได้ | ชั่วโมง |
|---|---|---|
| [6.1 พื้นฐาน บัญชี และค่าใช้จ่าย](aws/1-fundamentals.md) | เปิดบัญชีปลอดภัย ใช้ CLI โดยไม่มี key ถาวร | 3 |
| [6.2 IAM](aws/2-iam.md) | อ่าน policy ออก แก้ `AccessDenied` ให้ CI เข้า AWS ด้วย OIDC | 5 |
| [6.3 VPC](aws/3-vpc.md) | แบ่ง subnet และอธิบายทางเดินของ packet | 4 |
| [6.4 EC2](aws/4-ec2.md) | เปิดเครื่องที่ตั้งค่าตัวเอง เข้าโดยไม่เปิด SSH | 3 |
| [6.5 Linux และ "เข้าไม่ได้" 8 สาเหตุ](aws/5-linux-troubleshoot.md) | ไล่ปัญหาเป็นชั้นและพิสูจน์ทุกขั้น | 5 |

**ส่วนที่สอง: ข้อมูลไม่หาย ระบบไม่ล่ม** (20 ชั่วโมง)

| ตอน | เรียนแล้วทำอะไรได้ | ชั่วโมง |
|---|---|---|
| [6.6 S3](aws/6-s3.md) | เก็บไฟล์ไม่ให้หลุด กู้ไฟล์ที่ลบ คุมค่าเก็บ | 3 |
| [6.7 EBS และ EFS](aws/7-ebs-efs.md) | เลือกที่เก็บถูกแบบ และกู้จาก snapshot | 2 |
| [6.8 Database](aws/8-database.md) | แยก Multi-AZ, replica, backup และกู้ย้อนเวลา | 4 |
| [6.9 Load balancing](aws/9-load-balancing.md) | วัด request ที่เสียตอนเครื่องล่ม อ่าน 502–504 | 4 |
| [6.10 Auto Scaling](aws/10-auto-scaling.md) | เครื่องซ่อมตัวเอง เปลี่ยนเวอร์ชันโดยไม่ล่ม | 5 |
| [6.11 Route 53, CloudFront, ACM](aws/11-dns-cdn.md) | domain, HTTPS และ CDN | 2 |

ตอน 6.8 และ 6.9 มี lab ในเครื่องที่ **ไม่ต้องมีบัญชี AWS** เริ่มจากสองตอนนี้ก่อนได้

## กันเงินรั่ว อ่านก่อนสร้างอะไร

- ใช้ **Free plan** ตอนเรียน และตั้ง Budgets ให้เตือน **มันเตือน แต่ไม่ได้ปิดให้**
- บทความที่พูดถึง "ฟรี 12 เดือน" ใช้กับบัญชีที่เปิดก่อน 15 กรกฎาคม 2025
- จบทุกครั้งด้วย `./down.sh` และ `./leftovers.sh`
- ตัวที่คนมักลืม: NAT Gateway, load balancer, EKS, disk, snapshot และ Elastic IP

## ไฟล์ของ lab

lab บน AWS อยู่ใน [`labs/aws`](../labs/aws) ส่วน lab ในเครื่องอยู่ใน [`labs/ha`](../labs/ha) และ [`labs/database`](../labs/database)

| ไฟล์ | ทำอะไร |
|---|---|
| `up.sh` / `down.sh` | สร้างและลบ VPC กับ EC2 ทั้งชุด ลบเฉพาะของที่มี tag ของ lab |
| `leftovers.sh` | แสดงของที่คิดเงินทั้ง Region ไม่ลบอะไร |
| `fault.sh` | ทำให้พัง 8 แบบ และซ่อมคืน |
| `iam/quiz.sh` | ทายผล IAM policy 15 ข้อ |
| `s3/up.sh`, `s3/down.sh` | bucket ที่ตั้งค่าปลอดภัยสำหรับฝึก |
| `ha/up.sh`, `status.sh`, `release.sh`, `down.sh` | แอปหลายเครื่องหลัง ALB, ดูสถานะ, ปล่อยเวอร์ชันใหม่ และลบ |

ต้องรันบน Linux, macOS ที่มี bash 4 ขึ้นไป หรือ WSL **ใช้กับบัญชีสำหรับเรียนเท่านั้น ห้ามใช้บัญชีของบริษัท**

**สถานะการทดสอบ:** script ทั้งหมดผ่านกับ AWS จำลอง และ user data รันผ่านใน container ของ Amazon Linux 2023 แต่ **ยังไม่ได้รันในบัญชี AWS จริง** ถ้าเจอปัญหา ให้ส่ง error มาได้ รายละเอียดใน [RESOURCES.md](../RESOURCES.md)

## บริการที่จะเจอต่อไป

| ต้องการ | บริการ | เลือกเมื่อ | รอบ |
|---|---|---|---|
| รัน container | ECS บน Fargate | ไม่อยากดูแล server หรือ cluster | [8.12](k8s/12-aws-choices.md) |
| รัน container | EKS | ต้องใช้ความสามารถของ Kubernetes จริง | [8.14](k8s/14-eks.md) |
| รัน function | Lambda | งานสั้น เกิดเป็นครั้งคราว | 8 |

ตอนออกแบบ ใช้ [Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) ทั้ง 6 ด้านเป็น checklist: operational excellence, security, reliability, performance efficiency, cost optimization, sustainability

## สอบจบบท

- [ ] root มี MFA และไม่มี access key ทั้งบัญชีไม่มี key ที่ไม่รู้ว่าใช้ทำอะไร
- [ ] ได้ IAM quiz อย่างน้อย 13 จาก 15 และอธิบายข้อที่ผิดได้
- [ ] วาด VPC สอง AZ จากความจำ พร้อม route table และ security group
- [ ] แอปรันบน EC2 โดยไม่มี port 22 เปิด
- [ ] workflow บน GitHub เข้า AWS ได้โดยไม่มี key และ branch อื่นเข้าไม่ได้
- [ ] แก้ครบ 8 สาเหตุ ข้อละไม่เกิน 5 นาที พร้อมบันทึกหลักฐาน
- [ ] กู้ไฟล์ S3 ที่ถูกลบ และกู้ตารางที่ถูก `DROP` ได้เอง พร้อมบอก RPO และ RTO ที่วัดได้
- [ ] มีตารางผลการทดลอง 5 ข้อของ load balancer พร้อมคำอธิบายว่าทำไมได้ตัวเลขนั้น
- [ ] ฆ่าเครื่องหนึ่งเครื่องหลัง ALB แล้วระบบกลับมาครบเอง และปล่อยเวอร์ชันใหม่โดย request เสียเป็นศูนย์
- [ ] `leftovers.sh` ว่าง และหน้า Billing ไม่มีรายการที่อธิบายไม่ได้
- [ ] ตอบคำถามสัมภาษณ์[รอบ 2](../interview/round-2.md) และ[รอบ 3](../interview/round-3.md) ได้ระดับ 2 ขึ้นไปทุกข้อ

[← ก่อนหน้า: CI/CD](05-cicd.md) · [เริ่มตอน 6.1 →](aws/1-fundamentals.md)
