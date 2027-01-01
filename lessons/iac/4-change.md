# 7.4 เปลี่ยนของที่มีอยู่แล้ว: moved, import และ drift

**จบตอนนี้ทำได้:** จัดโค้ดใหม่โดยไม่ลบของจริง รับของที่สร้างด้วยมือเข้ามาดูแล และจับได้เมื่อมีคนแก้นอกโค้ด

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [7.3](3-state.md)

สร้างของใหม่เป็นส่วนที่ง่าย งานจริงเกือบทั้งหมดคือการแก้ระบบที่มีคนใช้อยู่ ตัวอย่างอยู่ใน [`examples/change`](../../labs/terraform/examples/change) และ [`examples/adopt`](../../labs/terraform/examples/adopt)

> `examples/change` มี RDS ซึ่งใช้เวลาสร้างนาทีกว่าแม้บนตัวจำลอง ถ้าไม่อยากรอ ลบ block `aws_db_instance` ออกก่อน

## 1. แก้ในของเดิม หรือลบแล้วสร้างใหม่

ช่องเดียวกันใน resource เดียวกันให้ผลต่างกันได้ database ตัวเดียว เปลี่ยนสองช่อง

```console
  # aws_db_instance.main will be updated in-place
      ~ identifier  = "orders" -> "orders-v2"
Plan: 0 to add, 1 to change, 0 to destroy.
```

```console
  # aws_db_instance.main must be replaced
      ~ username    = "app" -> "shop" # forces replacement
Plan: 1 to add, 0 to change, 1 to destroy.
```

อันหลังคือลบ database ทั้งก้อน ไม่มีทางรู้จากโค้ด ต้องดู plan เท่านั้น หรือเปิดเอกสารของ provider ช่องที่เปลี่ยนไม่ได้จะเขียนว่า *Forces new resource*

"in-place" ก็ไม่ได้แปลว่าไม่มีผลกระทบ การเปลี่ยนขนาด RDS เป็น in-place แต่ database restart

## 2. lifecycle: สามสวิตช์

**`prevent_destroy`** ห้ามลบ ใส่กับของที่มีข้อมูล

```hcl
lifecycle {
  prevent_destroy = true
}
```

```console
Error: Instance cannot be destroyed

Resource aws_db_instance.main has lifecycle.prevent_destroy set, but the plan
calls for this resource to be destroyed.
```

กันได้เฉพาะเมื่อ block นี้ยังอยู่ในโค้ด **ถ้าลบ resource ทั้งก้อนออกจากไฟล์ การป้องกันก็หายไปด้วย** จึงควรเปิด `deletion_protection` ของ RDS คู่กัน ซึ่ง AWS เป็นคนห้ามเอง

**`create_before_destroy`** สร้างตัวใหม่ก่อน แล้วค่อยลบตัวเก่า

```console
+/- create replacement and then destroy
aws_vpc.b: Creating...
aws_vpc.b: Creation complete after 0s [id=vpc-10cfc1e62c6e3c322]
aws_vpc.b (deposed object b087c2ea): Destroying... [id=vpc-fd0feab41f58f1347]
```

ใช้กับของที่หยุดไม่ได้ ติดข้อเดียวคือสองตัวอยู่พร้อมกันชั่วครู่ ชื่อจึงต้องไม่ชนกัน ใช้ `name_prefix` แทน `name`

**`ignore_changes`** ยอมให้ช่องนี้ต่างจากโค้ด

```hcl
lifecycle {
  ignore_changes = [desired_capacity]   # Auto Scaling เป็นคนปรับ
}
```

ใช้เมื่อมี**เจ้าของอื่นที่ตั้งใจให้เป็น** ไม่ใช่เพื่อปิดเสียง plan ที่ไม่เข้าใจ

## 3. เปลี่ยนชื่อใน code ต้องบอกด้วย `moved`

`aws_security_group.web` ชื่อไม่ตรงแล้ว อยากเรียกว่า `app` แก้ชื่อใน code อย่างเดียว

```console
  # aws_security_group.app will be created
  # aws_security_group.web will be destroyed
  # aws_vpc_security_group_ingress_rule.http must be replaced
Plan: 2 to add, 0 to change, 2 to destroy.
```

Terraform เห็นแค่ว่าของเก่าหายไปจากโค้ดและมีของใหม่โผล่มา มันเดาไม่ได้ว่าเป็นชิ้นเดียวกัน บอกมัน

```hcl
moved {
  from = aws_security_group.web
  to   = aws_security_group.app
}
```

```console
  # aws_security_group.web has moved to aws_security_group.app

Plan: 0 to add, 0 to change, 0 to destroy.
```

**ใช้ทุกครั้งที่ที่อยู่เปลี่ยน** ไม่ว่าจะเปลี่ยนชื่อ ย้ายเข้า module หรือเปลี่ยนจาก `count` เป็น `for_each`

| กรณี | from → to |
|---|---|
| เปลี่ยนชื่อ | `aws_subnet.db` → `aws_subnet.database` |
| ย้ายเข้า module | `aws_vpc.main` → `module.network.aws_vpc.main` |
| count → for_each | `aws_iam_user.this[1]` → `aws_iam_user.this["bob"]` |

คำสั่ง `terraform state mv` ทำได้เหมือนกัน แต่ทำทันทีโดยไม่มี plan ให้ดู ไม่ผ่าน review และต้องทำซ้ำทีละ environment ใช้ `moved` ก่อนเสมอ เก็บ block ไว้จนทุก environment apply ครบแล้วค่อยลบ

**จัดโค้ดใหม่ต้องได้ plan ที่เป็น 0/0/0** ถ้าจะเปลี่ยนค่าด้วย ให้แยกเป็นอีก PR

## 4. เลิกดูแลโดยไม่ลบ: `removed`

ลบ block ออกจากโค้ด = สั่งลบของจริง ถ้าแค่อยากยกให้ทีมอื่นดูแลต่อ

```hcl
removed {
  from = aws_vpc.main

  lifecycle {
    destroy = false
  }
}
```

```console
 # aws_vpc.main will no longer be managed by Terraform, but will not be destroyed
 # (destroy = false is set in the configuration)

Plan: 0 to add, 0 to change, 0 to destroy.
```

## 5. รับของที่สร้างด้วยมือเข้ามา: `import`

บริษัทส่วนใหญ่มีของที่คลิกสร้างไว้ก่อนมี Terraform เราจะรับ network ที่ [`labs/aws/up.sh`](../../labs/aws/up.sh) สร้างไว้เข้ามา โดยไม่สร้างใหม่

```bash
cd labs/aws && MY_IP=203.0.113.7 ./up.sh --yes     # ใน terminal ที่ source env.sh แล้ว
cd ../terraform/examples/adopt && terraform init
```

### ขั้น 1: หาว่ามีอะไรบ้าง

Terraform 1.14 ขึ้นไปค้นของใน AWS ได้เอง เขียนเงื่อนไขในไฟล์ `.tfquery.hcl`

```hcl
list "aws_subnet" "lab" {
  provider = aws

  config {
    filter {
      name   = "tag:Project"
      values = ["lean-devops-lab"]
    }
  }
}
```

```console
$ terraform query
list.aws_vpc.lab      ...id=vpc-5aa1f2c3a60831521...      lean-devops-lab-main
list.aws_subnet.lab   ...id=subnet-2856cb25712d61bca...   lean-devops-lab-public-a
list.aws_subnet.lab   ...id=subnet-149cbc1cf76b6e0df...   lean-devops-lab-private-a
...
```

resource ที่ค้นแบบนี้ได้มีเพิ่มขึ้นเรื่อย ๆ provider 6.75.0 มี 291 ชนิด ถ้าไม่มี ใช้ AWS CLI หา ID แทน

### ขั้น 2: เขียนโค้ดให้ตรงกับของจริง

ให้ Terraform ร่างให้ได้ด้วย `terraform query -generate-config-out=found.tf`

```hcl
resource "aws_subnet" "lab_0" {
  provider                       = aws
  arn                            = "arn:aws:ec2:ap-southeast-1:123456789012:subnet/subnet-2856…"
  assign_ipv6_address_on_creation = false
  availability_zone              = "ap-southeast-1a"
  availability_zone_id           = "apse1-az1"
  cidr_block                     = "10.20.1.0/24"
  customer_owned_ipv4_pool       = ""
  ...
```

ได้ 261 บรรทัดสำหรับ VPC หนึ่งอันกับ subnet สี่อัน ใส่ทุกช่องมาหมด และใส่ ID ตรง ๆ แทนการอ้างถึงกัน **ใช้เป็นข้อมูลอ้างอิงแล้วเขียนเองให้สั้น** ฉบับที่เขียนเองอยู่ใน [`main.tf`](../../labs/terraform/examples/adopt/main.tf) ยาวไม่ถึง 65 บรรทัดรวมทุกอย่าง

### ขั้น 3: จับคู่โค้ดกับ ID

```hcl
import {
  to = aws_vpc.main
  id = "vpc-5aa1f2c3a60831521"
}
```

```console
$ terraform plan
  # aws_internet_gateway.main will be imported
  # aws_route_table.public will be imported
  # aws_subnet.this["private-a"] will be imported
  # aws_subnet.this["private-b"] will be imported
  # aws_subnet.this["public-a"] will be imported
  # aws_subnet.this["public-b"] will be imported
  # aws_vpc.main will be imported
Plan: 7 to import, 0 to add, 0 to change, 0 to destroy.
```

**เป้าหมายคือ `0 to add, 0 to change, 0 to destroy`** ลองจงใจเขียนผิดหนึ่งช่อง

```console
  # aws_vpc.main will be updated in-place
      ~ enable_dns_hostnames = true -> false
Plan: 7 to import, 0 to add, 1 to change, 0 to destroy.
```

ตรงนี้ plan กำลังบอกว่า **โค้ดเราผิด ไม่ใช่ของจริงผิด** แก้โค้ดให้ตรงของจริงก่อน จน plan ว่าง แล้วค่อย apply

### ขั้น 4: apply แล้วลบ block `import`

```console
Apply complete! Resources: 7 imported, 0 added, 0 changed, 0 destroyed.
$ rm imports.tf && terraform plan
No changes. Your infrastructure matches the configuration.
```

คำสั่งเก่า `terraform import aws_vpc.main vpc-…` ยังใช้ได้ แต่เขียน state ทันทีโดยไม่มี plan และทำทีละชิ้น

เรียงลำดับเมื่อมีของเยอะ: เริ่มจากของที่เปลี่ยนน้อยและพังยาก (network) ทีละกลุ่มเล็ก แล้วปิดสิทธิ์แก้ใน console ของกลุ่มที่รับมาแล้ว ไม่อย่างนั้นจะ drift ทันที

## 6. Drift: ของจริงไม่ตรงกับโค้ด

มีคนแก้ tag ใน console

```console
$ terraform plan
  ~ resource "aws_vpc" "main" {
      ~ tags = {
          ~ "Name" = "hacked" -> "change"
        }
Plan: 0 to add, 1 to change, 0 to destroy.
```

อ่านลูกศรให้ถูกทาง: ซ้ายคือของจริงตอนนี้ ขวาคือโค้ด ถ้า apply จะ**เปลี่ยนกลับ**ตามโค้ด เจอแล้วมีสองทาง

- ของจริงผิด → apply
- ของจริงถูก (มีคนแก้ด่วนตอนตีสาม) → แก้โค้ดให้ตรง

**ถามคนแก้ก่อน apply** ไม่อย่างนั้นอาจลบการแก้ที่ทำให้ระบบยังอยู่

### กับดัก: plan บอก No changes แต่ port 22 เปิดอยู่

ลองเปิด SSH ให้ทั้งโลกด้วยมือ

```bash
aws ec2 authorize-security-group-ingress --group-id <sg-id> \
  --protocol tcp --port 22 --cidr 0.0.0.0/0
```

```console
$ terraform plan
No changes. Your infrastructure matches the configuration.
```

plan ไม่ได้โกหก โค้ดเราบอกว่า "ต้องมีกฎ port 80 ข้อนี้" และมันก็มีอยู่จริง **Terraform ไม่ได้พูดถึงของที่ไม่ได้อยู่ในโค้ด** กฎที่เพิ่มมาเป็นของแยกอีกชิ้นที่มันไม่เคยรู้จัก

ดูให้ลึกขึ้นด้วย `-refresh-only` ซึ่งเทียบกับที่จำไว้ครั้งก่อน

```console
$ terraform plan -refresh-only
Note: Objects have changed outside of Terraform

  # aws_security_group.app has changed
      ~ ingress = [
          + {
              + cidr_blocks = [
                  + "0.0.0.0/0",
                ]
              + from_port   = 22
```

แต่ใครจะรันแบบนี้ทุกวัน ทางที่ดีกว่าคือประกาศในโค้ดว่า **"มีแค่นี้เท่านั้น"**

```hcl
resource "aws_vpc_security_group_rules_exclusive" "app" {
  security_group_id = aws_security_group.app.id
  ingress_rule_ids  = [aws_vpc_security_group_ingress_rule.http.id]
  egress_rule_ids   = []
}
```

```console
$ terraform plan
  # aws_vpc_security_group_rules_exclusive.app will be updated in-place
      ~ ingress_rule_ids  = [
          - "sgr-dc266c3acb8ee3416",
        ]
Plan: 0 to add, 1 to change, 0 to destroy.
```

apply แล้ว port 22 ปิด provider มีตระกูล `*_exclusive` แบบนี้ให้ IAM policy และ Route 53 ด้วย ใช้กับเรื่องที่เกี่ยวกับความปลอดภัย

ถึงอย่างนั้นก็เห็นแค่ของที่โค้ดเอ่ยถึง EC2 ที่มีคนคลิกสร้างทั้งเครื่องจะไม่โผล่ใน plan ไหนเลย เรื่องนั้นต้องใช้ AWS Config หรือการจำกัดสิทธิ์ใน console

### ตรวจทุกคืน

```bash
terraform plan -detailed-exitcode -lock=false   # 0 = ตรง, 2 = ต่าง, 1 = error
```

ตั้งให้ CI รันตามเวลาแล้วแจ้งเมื่อได้ 2 งานนี้แค่อ่าน จึงไม่ต้องถือ lock ไปขวางคนอื่น

## 7. บังคับสร้างใหม่ชิ้นเดียว

เครื่องเพี้ยนและอยากได้ตัวใหม่ทั้งที่โค้ดไม่เปลี่ยน

```console
$ terraform plan -replace=aws_vpc_security_group_ingress_rule.http
  # aws_vpc_security_group_ingress_rule.http will be replaced, as requested
Plan: 1 to add, 0 to change, 1 to destroy.
```

ส่วน `-target=` ทำเฉพาะบางชิ้น เก็บไว้ใช้ตอนฉุกเฉิน ใช้เป็นประจำแล้วโค้ดกับของจริงจะห่างกันโดยไม่มีใครเห็น

## 8. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ทุกตัวอย่างรันจริงกับ AWS จำลอง รวมการรับ network 7 ชิ้นจากบท 6 เข้ามาโดยไม่เปลี่ยนอะไร และ CI ตรวจซ้ำทุกครั้ง ของจริงใน AWS มักมีช่องที่ตัวจำลองไม่คืนมา ครั้งแรกที่ import จึงมักต้องแก้โค้ดหลายรอบกว่า plan จะว่าง

## แบบฝึก

1. เปลี่ยนชื่อ resource โดยไม่ใช้ `moved` ดู plan แล้วเพิ่ม `moved`
2. ทำ import ทั้งสี่ขั้นใน `examples/adopt` โดยลบไฟล์ `imports.tf` ก่อน แล้วเขียนเองด้วย ID จาก `terraform query`
3. รับ security group `lean-devops-lab-web` เข้ามาเพิ่ม จน plan ว่าง
4. ใช้ `removed` ปล่อย internet gateway แล้วตรวจด้วย AWS CLI ว่ายังอยู่
5. **ทำให้พัง:** เปิด port 22 ด้วยมือ แล้วพิสูจน์ว่า plan ปกติไม่เห็น
6. **โจทย์ซ่อม:** ทำ[ข้อ 2, 3, 7 และ 8](../../labs/terraform/drills/README.md)

<details><summary>แนวตอบข้อ 3</summary>

ต้องมี `aws_security_group` หนึ่งก้อน และ `aws_vpc_security_group_ingress_rule` ต่อกฎ ใช้ ID ของกฎ (`sgr-…`) จาก `aws ec2 describe-security-group-rules` ช่อง `description` ของ security group แก้ไม่ได้หลังสร้าง ถ้าเขียนไม่ตรง plan จะขึ้น `-/+`
</details>

## เช็กความเข้าใจ

1. PR เขียนว่า "จัดโครงสร้างไฟล์ใหม่" แต่ plan ขึ้น 3 to destroy ขาดอะไร
2. ทำไม `prevent_destroy` อย่างเดียวไม่พอป้องกัน database
3. import แล้ว plan ขึ้น `1 to change` ควรแก้ที่ไหน
4. ทำไมคนเปิด port 22 แล้ว plan ไม่เห็น
5. พบ drift ตอนเช้า ทำไมไม่ควร apply ทันที

<details><summary>เฉลย</summary>

1. `moved` block ของชิ้นที่ย้ายที่อยู่
2. ลบ block ออกจากไฟล์แล้วการป้องกันหายไปด้วย ต้องเปิด `deletion_protection` ที่ RDS
3. แก้โค้ดให้ตรงของจริง ถ้า apply คือไปเปลี่ยนของที่มีคนใช้อยู่
4. กฎนั้นเป็นของแยกชิ้นที่ไม่อยู่ในโค้ด ต้องใช้ resource แบบ exclusive
5. อาจเป็นการแก้ฉุกเฉินที่ทำให้ระบบอยู่ได้ ถามก่อนแล้วเลือกว่าจะแก้โค้ดหรือแก้ของจริง
</details>

## อ่านต่อ

- [Refactoring ด้วย moved](https://developer.hashicorp.com/terraform/language/block/moved)
- [Import](https://developer.hashicorp.com/terraform/language/import)
- [lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle)

[← 7.3](3-state.md) · [ถัดไป: 7.5 Module และหลาย environment →](5-modules.md)
