# บทที่ 6: Cloud (AWS)

**เป้าหมาย:** ออกแบบ network และสิทธิ์บน AWS เอง รันแอปบน EC2 อย่างปลอดภัย และแก้ได้เมื่อเข้าไม่ได้ โดยไม่โดนบิลที่ไม่ได้ตั้งใจ

แผนนี้ใช้ AWS เพราะ [roadmap.sh](https://roadmap.sh/devops/how-to-become-devops-engineer) แนะนำให้ผู้เริ่มต้นใช้ โดยให้เหตุผลว่ามีผู้ใช้มากที่สุด ถ้าที่ทำงานใช้ Azure หรือ Google Cloud แนวคิดเหมือนกัน ต่างที่ชื่อ

ศัพท์ทุกคำเปิดดูได้ที่ [พจนานุกรมศัพท์](../GLOSSARY.md#aws)

## ภาพรวมสิ่งที่จะสร้าง

```mermaid
flowchart LR
  U[เรา] -- port 80 เฉพาะ IP เรา --> SG
  U -- IAM + MFA --> SSM[Session Manager]
  subgraph VPC
    SG[Security group] --> EC2[EC2: demo ใน Docker]
  end
  EC2 -- โทรออก 443 --> SSM
  EC2 -. สวม .-> R[IAM role]
```

## บทย่อย

| ตอน | เรียนแล้วทำอะไรได้ | ชั่วโมง |
|---|---|---|
| [6.1 พื้นฐาน บัญชี และค่าใช้จ่าย](aws/1-fundamentals.md) | เปิดบัญชีปลอดภัย ใช้ CLI โดยไม่มี key ถาวร | 3 |
| [6.2 IAM](aws/2-iam.md) | อ่าน policy ออก แก้ `AccessDenied` ให้ CI เข้า AWS ด้วย OIDC | 5 |
| [6.3 VPC](aws/3-vpc.md) | แบ่ง subnet และอธิบายทางเดินของ packet | 4 |
| [6.4 EC2](aws/4-ec2.md) | เปิดเครื่องที่ตั้งค่าตัวเอง เข้าโดยไม่เปิด SSH | 3 |
| [6.5 Linux และ "เข้าไม่ได้" 8 สาเหตุ](aws/5-linux-troubleshoot.md) | ไล่ปัญหาเป็นชั้นและพิสูจน์ทุกขั้น | 5 |

## กันเงินรั่ว อ่านก่อนสร้างอะไร

- ใช้ **Free plan** ตอนเรียน และตั้ง Budgets ให้เตือน **มันเตือน แต่ไม่ได้ปิดให้**
- บทความที่พูดถึง "ฟรี 12 เดือน" ใช้กับบัญชีที่เปิดก่อน 15 กรกฎาคม 2025
- จบทุกครั้งด้วย `./down.sh` และ `./leftovers.sh`
- ตัวที่คนมักลืม: NAT Gateway, load balancer, EKS, disk, snapshot และ Elastic IP

## ไฟล์ของ lab

อยู่ใน [`labs/aws`](../labs/aws)

| ไฟล์ | ทำอะไร |
|---|---|
| `up.sh` / `down.sh` | สร้างและลบ VPC กับ EC2 ทั้งชุด ลบเฉพาะของที่มี tag ของ lab |
| `leftovers.sh` | แสดงของที่คิดเงินทั้ง Region ไม่ลบอะไร |
| `fault.sh` | ทำให้พัง 8 แบบ และซ่อมคืน |
| `iam/quiz.sh` | ทายผล IAM policy 15 ข้อ |

ต้องรันบน Linux, macOS ที่มี bash 4 ขึ้นไป หรือ WSL **ใช้กับบัญชีสำหรับเรียนเท่านั้น ห้ามใช้บัญชีของบริษัท**

**สถานะการทดสอบ:** script ทั้งหมดผ่านกับ AWS จำลอง และ user data รันผ่านใน container ของ Amazon Linux 2023 แต่ **ยังไม่ได้รันในบัญชี AWS จริง** ถ้าเจอปัญหา ให้ส่ง error มาได้ รายละเอียดใน [RESOURCES.md](../RESOURCES.md)

## บริการที่จะเจอต่อไป

| ต้องการ | บริการ | เลือกเมื่อ | รอบ |
|---|---|---|---|
| เก็บไฟล์ | S3 | ไฟล์, backup, Terraform state | 3 |
| Database | RDS | ให้ AWS ดูแล backup และ patch | 3 |
| กระจายโหลด | ALB + Auto Scaling | มีมากกว่าหนึ่งเครื่อง | 3 |
| รัน container | ECS บน Fargate | ไม่อยากดูแล server หรือ cluster | 6 |
| รัน container | EKS | ต้องใช้ความสามารถของ Kubernetes จริง | 6 |
| รัน function | Lambda | งานสั้น เกิดเป็นครั้งคราว | 8 |

ตอนออกแบบ ใช้ [Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) ทั้ง 6 ด้านเป็น checklist: operational excellence, security, reliability, performance efficiency, cost optimization, sustainability

## สอบจบบท

- [ ] root มี MFA และไม่มี access key ทั้งบัญชีไม่มี key ที่ไม่รู้ว่าใช้ทำอะไร
- [ ] ได้ IAM quiz อย่างน้อย 13 จาก 15 และอธิบายข้อที่ผิดได้
- [ ] วาด VPC สอง AZ จากความจำ พร้อม route table และ security group
- [ ] แอปรันบน EC2 โดยไม่มี port 22 เปิด
- [ ] workflow บน GitHub เข้า AWS ได้โดยไม่มี key และ branch อื่นเข้าไม่ได้
- [ ] แก้ครบ 8 สาเหตุ ข้อละไม่เกิน 5 นาที พร้อมบันทึกหลักฐาน
- [ ] `leftovers.sh` ว่าง และหน้า Billing ไม่มีรายการที่อธิบายไม่ได้
- [ ] ตอบ[คำถามสัมภาษณ์รอบ 2](../interview/round-2.md) ได้ระดับ 2 ขึ้นไปทุกข้อ

[← ก่อนหน้า: CI/CD](05-cicd.md) · [เริ่มตอน 6.1 →](aws/1-fundamentals.md)
