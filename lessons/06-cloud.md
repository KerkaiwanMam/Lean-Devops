# บทที่ 6: Cloud (AWS)

**เป้าหมาย:** ออกแบบ network และสิทธิ์บน cloud ได้อย่างปลอดภัย และคุมค่าใช้จ่ายได้

แผนนี้ใช้ AWS เพราะ [roadmap.sh](https://roadmap.sh/devops/how-to-become-devops-engineer) แนะนำให้ผู้เริ่มต้นใช้ โดยให้เหตุผลว่ามีผู้ใช้มากที่สุด ถ้าที่ทำงานใช้ Azure หรือ Google Cloud ให้เรียนตัวนั้นแทน แนวคิดเหมือนกัน

## 6.1 ทำก่อนอย่างอื่น: กันเงินรั่ว

บัญชีใหม่ได้เครดิตสูงสุด $200 (ได้ทันที $100 และทำกิจกรรมเพิ่มได้อีกสูงสุด $100) Free plan จบเมื่อครบ 6 เดือนหรือเครดิตหมด แล้วแต่อะไรถึงก่อน ([AWS Free Tier FAQ](https://aws.amazon.com/free/free-tier-faqs/)) บทความเก่าที่พูดถึง "ฟรี 12 เดือน" ใช้กับบัญชีที่เปิดก่อน 15 กรกฎาคม 2025

- [ ] เปิด MFA ให้ root user และไม่สร้าง access key ให้ root
- [ ] ตั้ง AWS Budgets ให้แจ้งเตือนทางอีเมล **Budgets แจ้งเตือน แต่ไม่ได้หยุดการใช้งานให้เอง**
- [ ] ลบทรัพยากรทุกครั้งที่เลิกเรียน ตัวที่คนมักลืม: NAT Gateway, load balancer, EKS cluster, disk และ public IP ที่ไม่ได้ใช้

## 6.2 Shared responsibility

AWS ดูแลโครงสร้างที่อยู่ใต้บริการ ส่วนเราดูแลการตั้งค่า ข้อมูล และสิทธิ์ เช่น ถ้าตั้ง S3 bucket เป็นสาธารณะแล้วข้อมูลหลุด เป็นความรับผิดชอบของเรา

## 6.3 IAM: หัวใจของความปลอดภัย

- **คน** เข้าผ่าน IAM Identity Center หรือ federation พร้อม MFA
- **โปรแกรม** ใช้ IAM role ซึ่งให้ credential ชั่วคราว หมดอายุเอง ถ้าหลุดก็เสียหายน้อยกว่า
- access key ระยะยาวเป็นข้อยกเว้นที่ต้องมีเหตุผลบันทึกไว้ ([Well-Architected: IAM](https://docs.aws.amazon.com/wellarchitected/latest/framework/sec-iam.html))
- ให้สิทธิ์น้อยที่สุด เลี่ยง `"Action": "*"` คู่กับ `"Resource": "*"`

## 6.4 VPC

```text
VPC 10.0.0.0/16
├── public subnet  10.0.1.0/24  (AZ a)   route → Internet Gateway   : load balancer
├── public subnet  10.0.2.0/24  (AZ b)
├── private subnet 10.0.11.0/24 (AZ a)   ไม่มีทางเข้าตรงจากภายนอก     : แอป, database
└── private subnet 10.0.12.0/24 (AZ b)
```

- subnet เป็น public เพราะ **route table** มีเส้นทางไป Internet Gateway ไม่ใช่เพราะชื่อ
- **Security group** ผูกกับทรัพยากร จำสถานะการเชื่อมต่อได้ และอ้างถึง security group อื่นเป็นต้นทางได้ เช่น database รับเฉพาะจากกลุ่มของแอป
- กระจายอย่างน้อย 2 Availability Zone เพื่อทนต่อการล่มของ zone เดียว

## 6.5 บริการที่ควรรู้

| ต้องการ | บริการ | เลือกเมื่อ |
|---|---|---|
| รันเครื่อง | EC2 | ต้องคุม OS เอง |
| รัน container | ECS บน Fargate | ไม่อยากดูแล server หรือ cluster |
| รัน container | EKS | ต้องใช้ความสามารถของ Kubernetes จริง |
| รัน function | Lambda | งานสั้น เกิดเป็นครั้งคราว |
| เก็บไฟล์ | S3 | ไฟล์, backup, Terraform state |
| Database | RDS | ให้ AWS ดูแล backup และ patch |

ใช้ [Well-Architected Framework](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html) ทั้ง 6 ด้านเป็น checklist ตอนออกแบบ: operational excellence, security, reliability, performance efficiency, cost optimization, sustainability

## Lab

1. ทำ checklist ในหัวข้อ 6.1 ให้ครบก่อน
2. สร้าง VPC ตามแผนผังด้วยหน้า console **ทำมือหนึ่งครั้งให้เข้าใจ** บทหน้าจะเขียนเป็นโค้ด
3. รัน image ของ `demo` บน EC2 หนึ่งเครื่อง เข้าเครื่องผ่าน Session Manager โดยไม่เปิด port 22
4. ให้ CI จากบท 5 เข้าถึง AWS ด้วย OIDC โดย role รับเฉพาะ repo และ branch ของเรา
5. **ทำให้พัง:** ลบ route ไป Internet Gateway แล้วลบ rule ใน security group ทีละอย่าง เทียบอาการกับตารางในบท 2
6. ลบทุกอย่าง แล้วเปิดหน้า Billing ตรวจในวันถัดไป

## เช็กความเข้าใจ

1. อะไรทำให้ subnet หนึ่งเป็น public
2. ทำไม IAM role ดีกว่า access key สำหรับโปรแกรม
3. database ควรตั้ง security group อย่างไร

<details><summary>เฉลย</summary>

1. route table ของ subnet มีเส้นทางไป Internet Gateway
2. credential เป็นแบบชั่วคราว หมดอายุและหมุนเวียนเอง ไม่ต้องเก็บ secret ในเครื่อง
3. รับเฉพาะ port ของ database และเฉพาะจาก security group ของแอป
</details>

[← ก่อนหน้า](05-cicd.md) · [ถัดไป: Infrastructure as Code →](07-iac.md)
