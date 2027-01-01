# 7.2 ภาษา HCL: เขียนครั้งเดียว ใช้ได้หลายชุด

**จบตอนนี้ทำได้:** รับค่าจากภายนอก สร้างของหลายชิ้นจากข้อมูลชุดเดียว และเลือก `for_each` กับ `count` ถูก

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [7.1](1-start.md) และ CIDR จาก[ตอน 6.3](../aws/3-vpc.md)

ตัวอย่างอยู่ใน [`examples/language`](../../labs/terraform/examples/language) สร้าง VPC หนึ่งอันกับ subnet สี่อัน

## 1. โครงของภาษา

ทุกอย่างใน HCL มีแค่สองแบบ

```hcl
block_type "label" "label" {   # block: มีปีกกา
  argument = expression        # argument: ชื่อ = ค่า
}
```

Terraform อ่านไฟล์ `.tf` **ทุกไฟล์ในโฟลเดอร์รวมกันเป็นก้อนเดียว** ลำดับบรรทัดและชื่อไฟล์ไม่มีผล แยกไฟล์เพื่อให้คนหาเจอเท่านั้น ชื่อที่ใช้กันทั่วไปคือ `main.tf`, `variables.tf`, `outputs.tf`, `terraform.tf` ส่วนโฟลเดอร์ย่อยไม่ถูกอ่าน เว้นแต่เรียกเป็น module

## 2. อ้างถึงกัน และลำดับที่ได้มาฟรี

```hcl
resource "aws_vpc" "main" {
  cidr_block = var.cidr
}

resource "aws_subnet" "this" {
  vpc_id = aws_vpc.main.id      # ← อ้างถึง
}
```

| อยากได้ | เขียน |
|---|---|
| ค่าจาก resource | `aws_vpc.main.id` |
| ค่าจาก data source | `data.aws_ami.linux.id` |
| variable | `var.cidr` |
| local | `local.tags` |
| output ของ module | `module.network.vpc_id` |
| ชิ้นหนึ่งใน `for_each` | `aws_subnet.this["public-a"].id` |

การอ้าง `aws_vpc.main.id` บอก Terraform ไปในตัวว่า **VPC ต้องเสร็จก่อน subnet** มันสร้างกราฟจากการอ้างเหล่านี้ ชิ้นที่ไม่เกี่ยวกันทำพร้อมกันได้ (ค่าเริ่มต้นครั้งละ 10 ชิ้น) และลบย้อนลำดับให้

```mermaid
flowchart LR
  S[aws_subnet.this] --> V[aws_vpc.main]
  S --> Z[data.aws_availability_zones]
```

`depends_on` มีไว้สำหรับความเกี่ยวข้องที่มองไม่เห็นจากโค้ด เช่น แอปต้องรอ IAM policy ใช้เท่าที่จำเป็น ถ้าเขียนบ่อยแปลว่าควรอ้างค่าตรง ๆ แทน

## 3. variable: ค่าที่คนใช้เป็นคนกำหนด

```hcl
variable "environment" {
  description = "ชื่อ environment ใช้ในชื่อและ tag"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment ต้องเป็น dev หรือ prod"
  }
}
```

ไม่มี `default` คือบังคับให้ใส่ ส่งค่าได้หลายทาง ข้างล่างชนะข้างบน

1. `default`
2. environment variable `TF_VAR_environment=prod`
3. ไฟล์ `terraform.tfvars`
4. ไฟล์ `*.auto.tfvars`
5. `-var-file=prod.tfvars` และ `-var=environment=prod`

ใส่ค่าผิดจะรู้ตั้งแต่ plan

```console
$ terraform plan -var=environment=staging
Error: Invalid value for variable

  on variables.tf line 1:
   1: variable "environment" {
    │ var.environment is "staging"

environment ต้องเป็น dev หรือ prod
```

**เขียน `validation` ให้ค่าที่พลาดแล้วเจ็บ** ข้อความจะไปโผล่ต่อหน้าคนที่กำลังทำผิดพอดี ดีกว่าเขียนเตือนใน README

## 4. ชนิดข้อมูล

| ชนิด | ตัวอย่าง |
|---|---|
| `string`, `number`, `bool` | `"dev"`, `2`, `true` |
| `list(string)` | `["a", "b"]` มีลำดับ ซ้ำได้ |
| `set(string)` | ไม่มีลำดับ ไม่ซ้ำ |
| `map(string)` | `{ key = "value" }` |
| `object({ min = number, max = number })` | หลายช่อง คนละชนิด |

ระบุ `type` เสมอ จะได้ error ที่อ่านรู้เรื่อง

```console
Unsuitable value for var.subnets set using -var="subnets=...": a number is
required.
```

> **ไม่ใส่ `type` แล้วส่งค่าด้วย `-var`** Terraform ถือว่าทุกอย่างเป็นข้อความ ส่ง `-var='users=["a","b"]'` จะได้ข้อความยาวหนึ่งก้อน ไม่ใช่ list แล้วไปพังไกลจากต้นเหตุ เช่น `Invalid index` หรือ `cannot convert string to set`

## 5. locals และ output

`locals` คือค่าที่คำนวณไว้ใช้ซ้ำ คนใช้แก้จากข้างนอกไม่ได้

```hcl
locals {
  tags = {
    Project     = "lean-devops"
    Environment = var.environment
  }
}

provider "aws" {
  region = "ap-southeast-1"

  default_tags {
    tags = local.tags     # ติดทุกชิ้นที่ provider นี้สร้าง
  }
}
```

`default_tags` คุ้มมาก เขียนครั้งเดียว ทุกชิ้นมี tag บอกว่าเป็นของระบบไหน ใช้ดูค่าใช้จ่ายและหาของตกค้าง

`output` คือค่าที่ส่งออก ให้คนดูหรือให้ script ใช้ต่อ

```console
$ terraform output
subnet_ids = {
  "private-a" = "subnet-ca2481726448e98c8"
  "private-b" = "subnet-4d7f63c8229d4381b"
  "public-a" = "subnet-c5c5bd181b135d726"
  "public-b" = "subnet-1cb440ee24ba782c2"
}
vpc_id = "vpc-e22c50024428e8208"

$ terraform output -raw vpc_id          # ไม่มีเครื่องหมายคำพูด ใช้ใน script
vpc-e22c50024428e8208
```

## 6. data source: อ่านของที่มีอยู่

`resource` คือเราดูแล ส่วน `data` แค่อ่าน ไม่สร้างและไม่ลบ

```hcl
data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]   # ไม่เอา Local Zone
  }
}
```

ใช้กับของที่ทีมอื่นดูแล เช่น VPC กลาง หรือค่าที่เปลี่ยนตลอด เช่น AMI ล่าสุด

> AMI "ล่าสุด" จาก data source แปลว่าวันหนึ่ง plan จะขึ้นเองว่าเครื่องต้องเปลี่ยน ทั้งที่ไม่มีใครแก้โค้ด ดีถ้าระบบเปลี่ยนเครื่องได้โดยไม่ล่ม ([ตอน 6.10](../aws/10-auto-scaling.md)) อันตรายถ้าเป็นเครื่องเดียวที่มีข้อมูลอยู่

## 7. for_each: หลายชิ้นจากข้อมูลชุดเดียว

แทนที่จะเขียน subnet สี่ก้อนที่เกือบเหมือนกัน

```hcl
variable "subnets" {
  type = map(object({
    zone   = number
    number = number
  }))
  default = {
    public-a  = { zone = 0, number = 1 }
    public-b  = { zone = 1, number = 2 }
    private-a = { zone = 0, number = 11 }
    private-b = { zone = 1, number = 12 }
  }
}

resource "aws_subnet" "this" {
  for_each = var.subnets

  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.cidr, 8, each.value.number)
  availability_zone = data.aws_availability_zones.available.names[each.value.zone]

  tags = { Name = each.key }
}
```

```console
  # aws_subnet.this["private-a"] will be created
      + availability_zone  = "ap-southeast-1a"
      + cidr_block         = "10.20.11.0/24"
  ...
Plan: 5 to add, 0 to change, 0 to destroy.
```

เพิ่ม `public-c` อีกหนึ่งบรรทัด แล้ว plan บอก `1 to add` ของเดิมไม่ถูกแตะ

`for_each` รับ map หรือ set ของข้อความ ถ้ามี list ให้ครอบด้วย `toset(...)` และ **key ต้องรู้ค่าตั้งแต่ plan** ห้ามใช้ ID ที่ AWS ยังไม่ได้ออกให้ (ลองซ่อมใน[โจทย์ข้อ 5](../../labs/terraform/drills/README.md))

## 8. ทำไมไม่ใช้ count

`count` สร้างตามจำนวน แล้วเรียกแต่ละชิ้นด้วย**ลำดับ**

```hcl
resource "aws_iam_user" "this" {
  count = length(var.users)          # ["alice", "bob", "carol"]
  name  = var.users[count.index]
}
```

alice ลาออก ลบชื่อออกจาก list แล้ว plan

```console
  # aws_iam_user.this[0] will be updated in-place
      ~ name = "alice" -> "bob"
  # aws_iam_user.this[1] will be updated in-place
      ~ name = "bob" -> "carol"
  # aws_iam_user.this[2] will be destroyed
      - name = "carol" -> null

Plan: 0 to add, 2 to change, 1 to destroy.
```

**ตั้งใจเอา alice ออก แต่ account ที่ถูกลบคือของ carol** ส่วน account ของ alice ถูกเปลี่ยนชื่อเป็น bob โดยยังมี key และสิทธิ์เดิมของ alice ติดอยู่ เพราะทุกคนหลัง alice เลื่อนลำดับขึ้นมาหนึ่งช่อง

แบบ `for_each = toset(var.users)` เรียกแต่ละชิ้นด้วย**ชื่อ**

```console
  # aws_iam_user.this["alice"] will be destroyed
Plan: 0 to add, 0 to change, 1 to destroy.
```

| | ใช้เมื่อ |
|---|---|
| `for_each` | ของหลายชิ้นที่แต่ละชิ้นมีตัวตน (เกือบทุกกรณี) |
| `count = var.enabled ? 1 : 0` | เปิดหรือปิดของชิ้นเดียว |

## 9. ฟังก์ชัน และที่ลองเล่น

`terraform console` คือที่ทดลองโดยไม่กระทบอะไร

```console
$ terraform console
> cidrsubnet("10.20.0.0/16", 8, 11)
"10.20.11.0/24"
> [for n, s in var.subnets : n if startswith(n, "public")]
[
  "public-a",
  "public-b",
]
> toset(["b","a","b"])
toset([
  "a",
  "b",
])
> jsonencode({a=1, b=[true]})
"{\"a\":1,\"b\":[true]}"
```

ที่ใช้บ่อย

| ฟังก์ชัน | ทำ |
|---|---|
| `cidrsubnet(ช่วง, เพิ่มกี่ bit, ลำดับ)` | ตัด network โดยไม่ต้องคิดเอง |
| `merge(a, b)` | รวม map ตัวหลังทับตัวหน้า |
| `jsonencode(...)` | เขียน IAM policy โดยไม่ต้องพิมพ์ JSON ในข้อความ |
| `file(...)`, `templatefile(...)` | อ่านไฟล์ และใส่ค่าลงในไฟล์ |
| `try(a, b)`, `can(a)` | ลองแล้วถ้าพังใช้อีกค่า หรือแค่ถามว่าพังไหม |
| `[for x in list : ...]`, `{ for k, v in map : k => ... }` | แปลงข้อมูลทั้งชุด |

Terraform ไม่มีฟังก์ชันที่เราเขียนเองในภาษา ถ้าต้องคำนวณซับซ้อนมาก มักแปลว่าข้อมูลที่รับเข้ามาจัดรูปไม่ดี ให้แก้ที่ `variable` ก่อน

## 10. `dynamic` และเมื่อไรควรหยุดฉลาด

`for_each` ใช้กับ block ซ้อนข้างในไม่ได้ ต้องใช้ `dynamic`

```hcl
dynamic "ingress" {
  for_each = var.ports

  content {
    from_port = ingress.value
    to_port   = ingress.value
    protocol  = "tcp"
  }
}
```

อ่านยากขึ้นทันที ก่อนใช้ดูว่า provider มี resource แยกชิ้นให้ไหม เช่น `aws_vpc_security_group_ingress_rule` ซึ่งใช้ `for_each` ธรรมดาได้

โค้ด infrastructure มีคนอ่านตอนตีสองขณะระบบล่ม เขียนซ้ำสองก้อนที่อ่านตรง ๆ ดีกว่า expression ซ้อนสามชั้นที่สั้นกว่า

## 11. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ผลทั้งหมดรันจริงกับ AWS จำลอง กรณี `count` เราดูถึง plan ซึ่งเป็นส่วนที่สำคัญ ตอน apply จริงตัวจำลองตอบ error เพราะสลับชื่อชนกัน จึงไม่ได้ยืนยันว่า AWS จริงจะหยุดหรือทำจนจบ ทั้งสองแบบไม่ใช่สิ่งที่ต้องการอยู่ดี

## แบบฝึก

1. เพิ่ม `public-c` และ `private-c` ใน AZ ที่สาม plan ต้องขึ้น `2 to add` เท่านั้น
2. เพิ่ม output ที่คืนเฉพาะ ID ของ subnet ที่ชื่อขึ้นต้นด้วย `public`
3. เพิ่ม `validation` ให้ `cidr` ต้องเป็น CIDR ที่ถูกต้อง ใบ้: `can(cidrhost(var.cidr, 0))`
4. เปิด `terraform graph` แล้วอธิบายว่าลูกศรแต่ละเส้นมาจากบรรทัดไหน
5. **ทำให้พัง:** ลบ `type` ของ `subnets` แล้วส่งค่าด้วย `-var` อ่าน error แล้วหาว่าทำไมมันไม่ชี้ที่ต้นเหตุ
6. **โจทย์ซ่อม:** ทำ[ข้อ 3](../../labs/terraform/drills/README.md) ย้ายจาก `count` ไป `for_each` โดยลบแค่ alice

<details><summary>แนวตอบข้อ 2 และ 6</summary>

ข้อ 2: `[for name, subnet in aws_subnet.this : subnet.id if startswith(name, "public")]`

ข้อ 6: เปลี่ยนเป็น `for_each` อย่างเดียวจะลบทุกคนแล้วสร้างใหม่ เพราะที่อยู่เปลี่ยนจาก `this[1]` เป็น `this["drill-bob"]` ต้องมี `moved` บอกว่าใครเป็นใคร ซึ่งเป็นเรื่องของ[ตอน 7.4](4-change.md)
</details>

## เช็กความเข้าใจ

1. Terraform รู้ได้อย่างไรว่าต้องสร้าง VPC ก่อน subnet
2. ทำไม `count` กับ list ของชื่อคนจึงอันตราย
3. `variable` กับ `local` ต่างกันอย่างไร
4. `data` กับ `resource` ต่างกันอย่างไรตอน destroy
5. `for_each = toset([for s in aws_subnet.this : s.id])` ผิดตรงไหน

<details><summary>เฉลย</summary>

1. จากการอ้าง `aws_vpc.main.id` ใน subnet
2. แต่ละคนถูกเรียกด้วยลำดับ เอาคนแรกออก ทุกคนเลื่อน จึงแก้และลบผิดคน
3. variable คนใช้กำหนดจากข้างนอก local คำนวณข้างใน
4. data ไม่ถูกลบ เพราะ Terraform แค่อ่าน
5. ID ยังไม่รู้ค่าตอน plan ให้ใช้ `for_each = aws_subnet.this` แล้วหยิบ `each.value.id`
</details>

## อ่านต่อ

- [for_each](https://developer.hashicorp.com/terraform/language/meta-arguments/for_each) และ [count](https://developer.hashicorp.com/terraform/language/meta-arguments/count)
- [Functions](https://developer.hashicorp.com/terraform/language/functions)
- [Style guide](https://developer.hashicorp.com/terraform/language/style)

[← 7.1](1-start.md) · [ถัดไป: 7.3 State →](3-state.md)
