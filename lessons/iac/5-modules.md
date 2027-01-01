# 7.5 Module และหลาย environment

**จบตอนนี้ทำได้:** รวมของที่ใช้ซ้ำเป็น module ที่คนอื่นใช้ได้โดยไม่ต้องอ่านข้างใน และแยก dev กับ prod ให้พลาดข้ามกันไม่ได้

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [7.4](4-change.md)

## 1. ปัญหา: copy โฟลเดอร์แล้วค่อย ๆ ต่างกัน

ต้องการ prod ที่เหมือน dev วิธีแรกที่ทุกคนคิดคือ copy ทั้งโฟลเดอร์ สามเดือนต่อมามีคนแก้ security group ใน dev แล้วลืมแก้ prod ไม่มีใครบอกได้ว่าความต่างไหนตั้งใจ

**module** คือโฟลเดอร์ของไฟล์ `.tf` ที่เรียกใช้ได้เหมือนฟังก์ชัน

| ฟังก์ชัน | module |
|---|---|
| parameter | `variable` |
| ค่าที่คืน | `output` |
| ข้างในซ่อนไว้ | resource |

ที่จริงเราเขียน module มาตั้งแต่ตอนแรก โฟลเดอร์ที่รัน `terraform apply` เรียกว่า **root module**

## 2. โครงของบทนี้

```text
labs/terraform/
├── modules/
│   ├── network/      VPC, subnet, route
│   └── web/          load balancer, Auto Scaling group, security group
└── live/
    ├── dev/          เรียก module ด้วยค่าของ dev   → state ของ dev
    └── prod/         เรียก module ด้วยค่าของ prod  → state ของ prod
```

ไฟล์ [`live/dev/main.tf`](../../labs/terraform/live/dev/main.tf) มีแค่นี้

```hcl
module "network" {
  source = "../../modules/network"

  name = local.name
  cidr = "10.20.0.0/16"
}

module "web" {
  source = "../../modules/web"

  name          = local.name
  vpc_id        = module.network.vpc_id
  subnet_ids    = module.network.public_subnet_ids
  allowed_cidrs = var.allowed_cidrs
  size          = { min = 1, max = 2 }
  user_data     = local.user_data
}
```

ความต่างทั้งหมดระหว่างสอง environment ตอบได้ด้วยคำสั่งเดียว

```console
$ diff live/dev/main.tf live/prod/main.tf
<       Environment = "dev"
>       Environment = "prod"
<   name = "lean-devops-dev"
>   name = "lean-devops-prod"
<   cidr = "10.20.0.0/16"
>   cidr = "10.30.0.0/16"
<   size          = { min = 1, max = 2 }
>   size          = { min = 2, max = 4 }
```

**dev ต่างจาก prod ได้แค่ขนาด ไม่ใช่รูปร่าง** ถ้า dev ไม่มี load balancer ปัญหาของ load balancer จะเจอครั้งแรกที่ prod

## 3. Module ที่ดีเป็นอย่างไร

**รับของเข้ามา ไม่ไปหาเอง** `web` รับ `vpc_id` และ `subnet_ids` จากข้างนอก มันจึงใช้กับ VPC ไหนก็ได้ และทดสอบโดยไม่ต้องมี network จริง แบบนี้เรียกว่า module composition เอกสารของ Terraform แนะนำให้[วางแบบแบน](https://developer.hashicorp.com/terraform/language/modules/develop/composition) คือ root เรียกทุกตัวแล้วต่อสายให้ แทนที่จะให้ module เรียก module ซ้อนกันหลายชั้น

**ช่องให้ปรับเท่าที่มีคนต้องการ** `web` มี 7 ช่อง ไม่มีช่องให้ปิด IMDSv2 หรือปิดการเข้ารหัส disk เพราะเราตัดสินใจแทนทุกทีมแล้วว่าต้องเปิด นี่คือคุณค่าจริงของ module มันไม่ได้ประหยัดบรรทัดเท่ากับที่มันใส่มาตรฐานให้ทุกที่

**ตรวจค่าที่รับเข้ามา** ชื่อ load balancer ยาวได้ 32 ตัว ถ้าไม่ตรวจเอง จะรู้หลัง apply ไปแล้วครึ่งทาง

```hcl
validation {
  condition     = length(var.name) <= 32
  error_message = "name ยาวได้ไม่เกิน 32 ตัว"
}
```

**ไม่มี block `provider` หรือ `backend` ข้างใน** สองอย่างนี้เป็นเรื่องของคนเรียก module บอกแค่ว่ารองรับเวอร์ชันช่วงไหน

```hcl
# modules/web/terraform.tf
required_providers {
  aws = {
    source  = "hashicorp/aws"
    version = ">= 6.0, < 7.0"    # กว้าง ให้ผู้เรียกเลือก
  }
}
```

### เมื่อไรยังไม่ควรทำ

- **มีที่ใช้ที่เดียว** เขียนตรง ๆ ก่อน พอมีที่สองที่สามค่อยแยก แล้วใช้ `moved` ย้ายเข้า module โดยไม่ลบของจริง
- **ครอบ resource เดียว** module `my-bucket` ที่ส่งต่อทุกช่องไปให้ `aws_s3_bucket` มีแต่เพิ่มชั้นให้อ่าน

## 4. Module ของคนอื่น

```hcl
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"   # จาก Terraform Registry
  version = "6.0.0"
}

module "network" {
  source = "git::https://github.com/acme/infra-modules.git//network?ref=v1.4.0"
}
```

- **ตรึงเวอร์ชันเสมอ** lock file จดแค่ provider **ไม่ได้จด module** ถ้าใช้ `ref=main` วันหนึ่ง prod จะเปลี่ยนเพราะมีคน merge ใน repo อื่น
- อ่านโค้ดก่อนใช้ module รันด้วยสิทธิ์ของเรา
- module สำเร็จรูปของ VPC และ EKS ใช้กันแพร่หลายและคุ้ม แต่ควรเขียนเองได้ก่อน เวลาพังจะได้รู้ว่ามันสร้างอะไร

ทีมที่ใช้ร่วมกันหลาย repo ปล่อย module เป็นเวอร์ชันแบบเดียวกับ library เปลี่ยนชื่อ variable คือ major version

## 5. แยก environment: โฟลเดอร์หรือ workspace

Terraform มี `terraform workspace new prod` ซึ่งใช้โค้ดโฟลเดอร์เดียวกับ state หลายชุด ดูสะดวก แต่[เอกสารเองบอกว่าไม่เหมาะ](https://developer.hashicorp.com/terraform/cli/workspaces#when-not-to-use-multiple-workspaces)กับกรณีที่แต่ละชุดต้องใช้สิทธิ์ต่างกัน

| | แยกโฟลเดอร์ | workspace |
|---|---|---|
| รู้ว่ากำลังทำกับชุดไหน | ดูจาก path | ต้องรัน `workspace show` |
| backend และสิทธิ์ | แยกได้ คนละบัญชีได้ | ใช้ร่วมกัน |
| ต่างกันตรงไหน | `diff` สองไฟล์ | กระจายอยู่ใน `terraform.workspace == "prod" ? …` |
| เหมาะกับ | dev, prod | สำเนาชั่วคราวของระบบเดียวกัน |

บทนี้ใช้โฟลเดอร์ ความผิดพลาดที่แพงที่สุดคือคิดว่าอยู่ dev แต่อยู่ prod

แยกให้สุดคือ**คนละบัญชี AWS** ใช้ key ของ dev ไปแตะ prod ไม่ได้เลยต่อให้พิมพ์ผิด ใส่กันไว้ในโค้ดอีกชั้นได้

```hcl
provider "aws" {
  region              = "ap-southeast-1"
  allowed_account_ids = ["111122223333"]    # ผิดบัญชี = หยุดทันที
}
```

## 6. ส่งการเปลี่ยนแปลงจาก dev ไป prod

1. แก้ module แล้ว apply ที่ dev
2. ใช้ไปสักพัก
3. apply ที่ prod ด้วยโค้ดเดียวกัน

แบบอ้าง path (`../../modules/web`) ทั้งสองที่เปลี่ยนพร้อมกันใน commit เดียว ง่าย แต่ถ้า dev พังอยู่ จะแก้ด่วนที่ prod ไม่ได้ ทีมใหญ่จึงเปลี่ยนเป็น `?ref=v1.4.0` แล้วขยับเลขทีละ environment เริ่มจากแบบง่ายก่อน

## 7. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

สร้างและลบ dev กับ prod **พร้อมกัน**บน AWS จำลอง ได้ชุดละ 30 ชิ้น state แยกกัน ไม่ชนกัน ลบแล้วไม่มี VPC เหลือ ส่วน `allowed_account_ids` และ module จาก Registry หรือ Git เขียนตามเอกสาร ยังไม่ได้รัน

## แบบฝึก

1. สร้าง `live/staging` เปลี่ยนให้น้อยบรรทัดที่สุด อย่าลืม `key` ของ backend
2. เพิ่ม output `security_group_id` ใน `web` แล้วให้ `live/dev` แสดง
3. อ่าน `modules/web/variables.tf` อย่างเดียว แล้วบอกว่าใช้ module นี้อย่างไร ถ้าบอกไม่ได้ ตรงไหนขาด
4. **ทำให้พัง:** ลืมเปลี่ยน `key` ของ backend ใน staging ให้ยังเป็นของ dev แล้ว **plan (อย่า apply)** เกิดอะไรขึ้น
5. **โจทย์ซ่อม:** เพื่อนย้าย `aws_vpc.main` เข้าไปใน `module.network` แล้ว plan ขึ้นว่าจะลบ VPC แก้อย่างไร

<details><summary>แนวตอบข้อ 4 และ 5</summary>

ข้อ 4: staging เห็น state ของ dev แล้ววางแผนเปลี่ยน dev ให้กลายเป็น staging ขึ้น `must be replaced` ยาวเหยียด นี่คือเหตุผลที่ต้องอ่าน plan ทุกครั้ง

ข้อ 5: `moved { from = aws_vpc.main  to = module.network.aws_vpc.main }` ใส่ที่ root
</details>

## เช็กความเข้าใจ

1. ทำไม module ไม่ควรมี block `provider`
2. lock file ตรึงเวอร์ชันของ module ไหม
3. ทำไมไม่ใช้ workspace แยก dev กับ prod
4. module ที่มี variable 60 ตัวบอกอะไร

<details><summary>เฉลย</summary>

1. คนเรียกต้องเป็นคนกำหนด region และบัญชี ใส่ไว้ข้างในแล้วใช้กับที่อื่นไม่ได้
2. ไม่ จดแค่ provider ต้องเขียนเวอร์ชันของ module เอง
3. ใช้ backend และสิทธิ์ร่วมกัน และดูไม่ออกว่ากำลังอยู่ชุดไหน
4. มันไม่ได้ตัดสินใจอะไรให้ แค่ส่งต่อ ควรแบ่งเล็กลงหรือเลิกใช้
</details>

## อ่านต่อ

- [Modules](https://developer.hashicorp.com/terraform/language/modules)
- [Module composition](https://developer.hashicorp.com/terraform/language/modules/develop/composition)

[← 7.4](4-change.md) · [ถัดไป: 7.6 ทั้งระบบของบท 6 เป็นโค้ด →](6-aws-system.md)
