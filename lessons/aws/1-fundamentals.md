# 6.1 พื้นฐาน AWS, บัญชี และค่าใช้จ่าย

**จบตอนนี้ทำได้:** เปิดบัญชีอย่างปลอดภัย ใช้ CLI โดยไม่มี key ถาวร และรู้ว่าอะไรคิดเงินก่อนจะกดสร้าง

## Cloud คืออะไร

Cloud คือ **เช่าคอมพิวเตอร์ของคนอื่นเป็นรายชั่วโมงหรือรายวินาที แล้วสั่งงานผ่าน API** ของเดิมต้องซื้อเครื่อง รอส่ง และคาดเดาล่วงหน้าว่าต้องใช้กี่เครื่อง ตอนนี้สร้างได้ในหนึ่งนาที และลบได้เมื่อไม่ใช้

| แบบ | เราดูแล | AWS ดูแล | ตัวอย่าง |
|---|---|---|---|
| **IaaS** | OS, แอป, ข้อมูล | เครื่อง, network จริง | EC2 |
| **PaaS / managed** | แอป, ข้อมูล | OS, patch, backup | RDS, Fargate |
| **Serverless** | โค้ด, ข้อมูล | เกือบทั้งหมด | Lambda, S3 |

ยิ่งลงล่างยิ่งดูแลน้อย แต่ปรับแต่งได้น้อยลง

## ที่ตั้ง: Region และ Availability Zone

```text
Region: ap-southeast-1 (สิงคโปร์)
├── AZ a  ── data center กลุ่มหนึ่ง มีไฟและ network ของตัวเอง
├── AZ b  ── อยู่ห่างพอที่เหตุเดียวกันไม่น่าล่มพร้อมกัน
└── AZ c
```

- **Region** คือเมืองหรือประเทศ ข้อมูลไม่ออกนอก Region เว้นแต่เราสั่ง
- **Availability Zone (AZ)** คือกลุ่ม data center ใน Region **ระบบที่ไม่อยากล่มต้องอยู่อย่างน้อย 2 AZ**
- **บริการระดับโลก** เช่น IAM และ Route 53 ไม่ผูกกับ Region

เลือก Region จาก: กฎหมายและที่เก็บข้อมูล → ใกล้ผู้ใช้ → มีบริการที่ต้องการไหม → ราคา

ไทยมี Region แล้วคือ `ap-southeast-7` มี 3 AZ แต่ต้อง **เปิดใช้เองก่อน** ([AWS Regions](https://docs.aws.amazon.com/global-infrastructure/latest/regions/aws-regions.html)) แผนนี้ใช้สิงคโปร์ `ap-southeast-1` เพราะใช้ได้ทันทีและตัวอย่างในเน็ตมีมากกว่า

> **หาของไม่เจอใน console?** ดูมุมขวาบนก่อนว่าอยู่ Region ไหน เป็นสาเหตุอันดับหนึ่งของ "เครื่องหาย" และของที่ลืมลบ

## Shared responsibility

| AWS รับผิดชอบ | เรารับผิดชอบ |
|---|---|
| อาคาร, ไฟ, เครื่อง, ตัวบริการ | ใครเข้าได้ (IAM), ตั้งค่า, ข้อมูล, patch OS บน EC2 |

จำสั้น ๆ: AWS ดูแล security **ของ** cloud เราดูแล security **ใน** cloud เหตุข้อมูลหลุดจาก bucket ที่ตั้งเป็นสาธารณะจึงเป็นความรับผิดชอบของเรา

## เปิดบัญชี

บัญชีใหม่เลือกได้สองแบบ ([Free Tier FAQ](https://aws.amazon.com/free/free-tier-faqs/))

| | Free plan | Paid plan |
|---|---|---|
| เครดิต | $100 ทันที และทำกิจกรรมได้อีกสูงสุด $100 | เหมือนกัน |
| ถูกเก็บเงินไหม | **ไม่** จนกว่าจะเปลี่ยนเป็น Paid | เก็บเมื่อเกินเครดิต |
| หมดเมื่อ | 6 เดือนหรือเครดิตหมด แล้วบัญชีปิด | ไม่หมด |
| บริการ | บางส่วน | ทั้งหมด |

**แนะนำ Free plan สำหรับรอบนี้** เพราะพลาดแล้วไม่เสียเงินจริง เปิดเมื่อพร้อมเรียนต่อเนื่อง เพราะนาฬิกา 6 เดือนเริ่มทันที

### ทำ 5 ข้อนี้ในชั่วโมงแรก

- [ ] **เปิด MFA ให้ root** root คือบัญชีที่ใช้อีเมลตอนสมัคร ทำได้ทุกอย่างรวมถึงปิดบัญชี
- [ ] **ไม่สร้าง access key ให้ root** แม้บทความไหนจะบอกให้ทำ
- [ ] **สร้างผู้ใช้สำหรับใช้งานประจำวัน** แล้วเก็บ root ไว้ใช้เฉพาะเรื่องที่จำเป็น
- [ ] **ตั้ง AWS Budgets** ให้ส่งอีเมล เช่น ที่ $5 และ $20 budget ที่แค่แจ้งเตือนไม่มีค่าใช้จ่าย ([FAQ](https://aws.amazon.com/aws-cost-management/aws-budgets/faqs/))
- [ ] **เลือก Region เดียวแล้วใช้แค่ที่นั่น** เวลาตรวจของค้างจะได้ดูที่เดียว

> **Budgets แจ้งเตือน แต่ไม่ได้ปิดให้** และข้อมูลค่าใช้จ่ายมาช้าหลายชั่วโมง นิสัยลบของทันทีที่เลิกเรียนจึงสำคัญกว่า

**ผู้ใช้ประจำวัน** ทำได้สองทาง

| ทาง | เหมาะกับ |
|---|---|
| **IAM Identity Center** | แนะนำ ใช้กับบริษัทและหลายบัญชีได้ |
| IAM user + MFA | บัญชีเดียวสำหรับเรียน ตั้งง่ายกว่า |

ทั้งสองทาง **ไม่ต้องสร้าง access key**

## ติดตั้งและ login ด้วย CLI

ติดตั้ง AWS CLI เวอร์ชัน 2 ตาม [คู่มือ](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) แล้ว

```bash
aws login                        # เปิด browser ให้ login ได้ credential ชั่วคราว
aws configure set region ap-southeast-1
aws sts get-caller-identity      # ตอนนี้ฉันคือใคร อยู่บัญชีไหน
```

- `aws login` ต้องใช้ CLI 2.32.0 ขึ้นไป หมดอายุแล้วก็ login ใหม่ ไม่มี key ค้างในเครื่อง ([AWS CLI setup](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-quickstart.html))
- ถ้าผู้ใช้ไม่ใช่ admin ต้องมี policy `SignInLocalDevelopmentAccess`
- ถ้าใช้ Identity Center ใช้ `aws configure sso` ครั้งแรก แล้ว `aws sso login`
- บทความเก่าที่สอน `aws configure` แล้ววาง access key คือวิธีที่ควรเลิก

**รัน `get-caller-identity` ก่อนทุกครั้งที่จะสร้างหรือลบ** ในงานจริง สั่งผิดบัญชีคือเหตุใหญ่ที่สุดแบบหนึ่ง

### อ่านผลจาก CLI

```bash
aws ec2 describe-instances \
  --filters Name=instance-state-name,Values=running \
  --query 'Reservations[].Instances[].[InstanceId,InstanceType,PublicIpAddress]' \
  --output table
```

- `--filters` ให้ AWS กรองก่อนส่งมา
- `--query` เลือกเฉพาะช่องที่ต้องการจากผล ใช้ภาษา JMESPath
- `--output` มี `json`, `text`, `table`

## ARN: ที่อยู่เต็มของทุกอย่าง

```text
arn:aws:s3:::my-bucket/file.txt
arn:aws:ec2:ap-southeast-1:111122223333:instance/i-0abc
         │        │              │          └ ทรัพยากร
       บริการ   Region        เลขบัญชี
```

ใช้ระบุเป้าหมายใน IAM policy ช่อง Region หรือบัญชีที่ว่าง แปลว่าบริการนั้นไม่ได้ใช้ช่องนั้น

## Tag: ป้ายที่ต้องติดทุกชิ้น

Tag คือคู่ชื่อกับค่า เช่น `Project=lean-devops-lab` ใช้ตอบว่า **ของใคร ใช้ทำอะไร ลบได้ไหม** และแยกค่าใช้จ่ายได้ lab ของรอบนี้ลบของโดยหาจาก tag

## อะไรคิดเงิน

| ของ | คิดเงินเมื่อ | จุดที่คนพลาด |
|---|---|---|
| EC2 | เปิดอยู่ | สั่ง **stop** แล้ว disk ยังคิดเงิน |
| EBS (disk) | มีอยู่ แม้ไม่ได้ใช้ | ค้างหลังลบเครื่อง |
| Public IPv4 | มีอยู่ $0.005 ต่อชั่วโมง ทุก IP | Elastic IP ที่ไม่ได้ผูก |
| NAT Gateway | มีอยู่ + ต่อ GB | ไม่มี traffic ก็คิด |
| Load balancer | มีอยู่ + ตามการใช้ | ลบแอปแล้วลืมตัวนี้ |
| ข้อมูลออกอินเทอร์เน็ต | ต่อ GB | ข้อมูลข้าม AZ ก็คิด |
| Snapshot | ต่อ GB | ไม่หายไปกับ disk |

ราคาจริงต่างกันตาม Region ให้ดู [VPC pricing](https://aws.amazon.com/vpc/pricing/) และ [EC2 pricing](https://aws.amazon.com/ec2/pricing/on-demand/)

## Lab

1. ทำ checklist 5 ข้อให้ครบ ถ่ายภาพหน้าที่เปิด MFA แล้วเก็บไว้
2. login ด้วย `aws login` แล้วรัน `get-caller-identity` แยกให้ออกว่าได้ user หรือ role
3. ใช้ [AWS Pricing Calculator](https://calculator.aws/) ประเมินเครื่อง `t3.micro` + disk 8 GB + public IP ถ้าเปิดทั้งเดือน เทียบกับเปิดวันละ 2 ชั่วโมง
4. รัน `labs/aws/leftovers.sh` บัญชีใหม่ควรว่าง จำหน้าตานี้ไว้เทียบทุกครั้งที่เลิกเรียน
5. **ทำให้พัง:** รัน `aws ec2 describe-instances --region ap-southeast-7` โดยยังไม่เปิดใช้ Region แล้วอ่าน error

## เช็กความเข้าใจ

1. stop เครื่อง EC2 แล้วยังเสียค่าอะไร
2. ทำไมวางระบบ 2 AZ แต่ไม่จำเป็นต้อง 2 Region
3. ฐานข้อมูล RDS ถูกเจาะเพราะรหัสผ่านง่าย ใครรับผิดชอบ

<details><summary>เฉลย</summary>

1. disk และ Elastic IP ถ้ามี ส่วน public IP ธรรมดาถูกคืนไปเมื่อ stop
2. 2 AZ กัน data center ล่มได้โดยค่าใช้จ่ายและความซับซ้อนเพิ่มไม่มาก 2 Region ใช้เมื่อต้องรอดแม้ทั้งเมืองล่ม
3. เรา เพราะรหัสผ่านและการเข้าถึงอยู่ฝั่งลูกค้า
</details>

[← ภาพรวมบท 6](../06-cloud.md) · [ถัดไป: 6.2 IAM →](2-iam.md)
