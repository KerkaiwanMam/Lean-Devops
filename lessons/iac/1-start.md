# 7.1 เริ่มต้น: ทำไมต้องเป็นโค้ด และวงจร plan → apply

**จบตอนนี้ทำได้:** สร้าง แก้ และลบทรัพยากร AWS ด้วย Terraform และอ่าน plan ออกว่าบรรทัดไหนอันตราย

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [6.1](../aws/1-fundamentals.md) และใช้ Docker เป็น

## 1. ปัญหา: script สร้างเป็น แต่แก้ไม่เป็น

บท 6 เราสร้าง network และเครื่องด้วย [`up.sh`](../../labs/aws/up.sh) ซึ่งเรียก AWS CLI ทีละคำสั่ง ดีกว่าคลิกใน console เพราะทำซ้ำได้ แต่ลองตอบคำถามเหล่านี้

- รันครั้งที่สองจะเกิดอะไร → script ของเราต้องเขียนดักเองว่า "มีแล้วให้หยุด"
- อยากเปลี่ยน tag อย่างเดียว → ต้องเขียน script ใหม่อีกตัว
- มีคนแก้ใน console ไปแล้ว ตอนนี้ของจริงเหมือนใน script ไหม → ไม่มีใครรู้
- พังกลางทางที่ขั้น 3 จาก 9 → ต้องไล่ลบเอง

script บอก **ขั้นตอน** ส่วน Terraform ให้เราบอก **ผลลัพธ์ที่ต้องการ** แล้วมันเทียบกับของจริงและคิดขั้นตอนเอง แบบแรกเรียก imperative แบบหลังเรียก declarative หลักเดียวกับ manifest ของ Kubernetes

| | AWS CLI ใน script | Terraform |
|---|---|---|
| เราเขียน | สร้าง VPC แล้วสร้าง subnet แล้ว… | ต้องมี VPC นี้ และ subnet นี้ |
| รันซ้ำ | ได้ของซ้ำ หรือ error | ไม่เกิดอะไร ถ้าตรงอยู่แล้ว |
| ก่อนทำจริง | ไม่รู้ว่าจะเกิดอะไร | `plan` บอกทุกบรรทัด |
| ลำดับ | เราเรียงเอง | คำนวณจากการอ้างถึงกัน |

การเก็บโครงสร้างพื้นฐานเป็นโค้ดแบบนี้เรียกว่า **Infrastructure as Code (IaC)** พอเป็นไฟล์ข้อความก็ review ใน pull request, ย้อนประวัติ และสร้างชุดที่สองได้

## 2. คำที่ต้องรู้ 5 คำ

| คำ | คือ |
|---|---|
| **resource** | ของหนึ่งชิ้นที่เราให้ Terraform ดูแล เช่น bucket หนึ่งใบ |
| **provider** | plugin ที่รู้วิธีคุยกับบริการหนึ่ง เช่น `hashicorp/aws` ตัว Terraform เองไม่รู้จัก AWS เลย |
| **state** | บันทึกว่า resource ในโค้ดคือของชิ้นไหนใน AWS (ลงลึก[ตอน 7.3](3-state.md)) |
| **plan** | รายการสิ่งที่จะทำ คำนวณจากโค้ด + state + ของจริง |
| **apply** | ลงมือทำตาม plan |

```mermaid
flowchart LR
  C[โค้ด .tf<br/>สิ่งที่ต้องการ] --> P{plan}
  S[state<br/>สิ่งที่เคยสร้าง] --> P
  A[(AWS<br/>ของจริงตอนนี้)] --> P
  P -->|คนอ่านแล้วเห็นด้วย| D[apply]
  D --> A
  D --> S
```

## 3. เตรียมเครื่อง โดยไม่ใช้บัญชี AWS

ติดตั้ง [Terraform](https://developer.hashicorp.com/terraform/install) และ [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) แล้วเปิด AWS จำลอง

```bash
cd labs/terraform
./emulator.sh start
source env.sh
```

ตัวจำลองชื่อ [moto](https://docs.getmoto.org/) รับคำสั่ง API เดียวกับ AWS แต่เก็บทุกอย่างไว้ใน memory ข้อดีคือพังได้ไม่จำกัดและไม่มีบิล ข้อเสียคือไม่มีเครื่องจริงให้เปิดเว็บ

> ⚠️ **ต้อง `source env.sh` ทุก terminal** ไฟล์นี้ตั้ง key ปลอมและชี้ไปที่ `127.0.0.1` ถ้าลืม และเครื่องคุณมี key จริงอยู่ Terraform จะสร้างของใน AWS จริง ตรวจด้วย `echo $AWS_ENDPOINT_URL`

## 4. ไฟล์แรก

[`examples/first/main.tf`](../../labs/terraform/examples/first/main.tf)

```hcl
terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

provider "aws" {
  region = "ap-southeast-1"
}

resource "aws_s3_bucket" "notes" {
  bucket = "lean-devops-notes"
}
```

อ่านทีละก้อน

- **`terraform`** ต้องใช้ Terraform และ provider เวอร์ชันไหน `~> 6.75` แปลว่า 6.75 ขึ้นไปแต่ไม่ถึง 7.0
- **`provider`** ตั้งค่าของ provider สังเกตว่า**ไม่มี key** มันหาจาก environment variable หรือ profile แบบเดียวกับ AWS CLI ห้ามเขียน key ลงในไฟล์ `.tf`
- **`resource "ชนิด" "ชื่อในโค้ด"`** ชนิดมาจาก provider ส่วนชื่อ (`notes`) เราตั้งเอง ใช้อ้างถึงภายในโค้ดเท่านั้น AWS ไม่รู้จักชื่อนี้ ชื่อจริงคือค่าใน `bucket`

## 5. init: ดาวน์โหลด provider

```console
$ cd examples/first
$ terraform init
Initializing provider plugins...
- Finding hashicorp/aws versions matching "~> 6.75"...
- Installing hashicorp/aws v6.75.0...

Terraform has been successfully initialized!
```

ได้ของสองอย่าง

| | คือ | commit ไหม |
|---|---|---|
| `.terraform/` | ตัว provider หลายร้อย MB | ❌ |
| `.terraform.lock.hcl` | เวอร์ชันและ checksum ที่ใช้จริง | ✅ |

lock file ทำหน้าที่เดียวกับ `package-lock.json` คือให้ทุกคนและ CI ได้ provider ตัวเดียวกันเป๊ะ อยากขยับเวอร์ชันต้องสั่ง `terraform init -upgrade`

ต้อง init ใหม่เมื่อเพิ่ม provider, เพิ่ม module หรือเปลี่ยนที่เก็บ state

## 6. plan: อ่านก่อนทำเสมอ

```console
$ terraform plan
  # aws_s3_bucket.notes will be created
  + resource "aws_s3_bucket" "notes" {
      + arn                         = (known after apply)
      + bucket                      = "lean-devops-notes"
      + force_destroy               = false
      + id                          = (known after apply)
      ...
    }

Plan: 1 to add, 0 to change, 0 to destroy.
```

`(known after apply)` คือค่าที่ AWS เป็นคนกำหนด ยังรู้ไม่ได้จนกว่าจะสร้าง

อ่านสามอย่างตามลำดับ

1. **บรรทัดสุดท้าย** ตัวเลข `destroy` เป็น 0 หรือเปล่า
2. **บรรทัดที่ขึ้นต้นด้วย `#`** แต่ละชิ้นจะโดนอะไร
3. **เครื่องหมายหน้าบรรทัด**

| เครื่องหมาย | แปลว่า | ระวัง |
|---|---|---|
| `+` | สร้าง | |
| `~` | แก้ในของเดิม | |
| `-` | ลบ | 🔴 |
| `-/+` | **ลบแล้วสร้างใหม่** | 🔴 ข้อมูลหาย และระบบหยุดช่วงหนึ่ง |
| `+/-` | สร้างใหม่ก่อน แล้วค่อยลบ | 🟡 ข้อมูลในตัวเก่าหายอยู่ดี |
| `<=` | อ่านข้อมูล | |

## 7. apply

```console
$ terraform apply
...
Do you want to perform these actions?
  Enter a value: yes

aws_s3_bucket.notes: Creating...
aws_s3_bucket.notes: Creation complete after 0s [id=lean-devops-notes]

Apply complete! Resources: 1 added, 0 changed, 0 destroyed.
```

รันอีกครั้งทันที

```console
$ terraform apply
No changes. Your infrastructure matches the configuration.
```

นี่คือคุณสมบัติที่ script ไม่มี ทำซ้ำกี่ครั้งก็ได้ผลเดิม เรียกว่า **idempotent**

## 8. แก้สองแบบที่ผลต่างกันมาก

**เพิ่ม tag** แก้ในของเดิมได้

```console
  # aws_s3_bucket.notes will be updated in-place
  ~ resource "aws_s3_bucket" "notes" {
      ~ tags                        = {
          + "Owner"   = "me"
        }
    }

Plan: 0 to add, 1 to change, 0 to destroy.
```

**เปลี่ยนชื่อ bucket** ทำไม่ได้ใน AWS Terraform จึงลบแล้วสร้างใหม่

```console
-/+ destroy and then create replacement
  # aws_s3_bucket.notes must be replaced
      ~ bucket  = "lean-devops-notes" -> "lean-devops-notebook" # forces replacement

Plan: 1 to add, 0 to change, 1 to destroy.
```

**`# forces replacement` ชี้ว่าช่องไหนเป็นต้นเหตุ** ถ้าเห็นคำนี้ที่ database ให้หยุดทันที ในโค้ดเราแก้แค่หนึ่งบรรทัดเท่ากันทั้งสองแบบ มีแต่ plan ที่บอกความต่าง

ลองใส่ไฟล์ใน bucket แล้ว apply การเปลี่ยนชื่อ

```console
aws_s3_bucket.notes: Destroying... [id=lean-devops-notes]

Error: deleting S3 Bucket (lean-devops-notes): operation error S3: DeleteBucket,
https response error StatusCode: 409 ... BucketNotEmpty
```

S3 ใจดีที่ไม่ยอมลบ bucket ที่มีของ แต่บริการส่วนใหญ่ไม่ใจดีแบบนี้ เช่น RDS ลบเลยถ้าตั้ง `skip_final_snapshot`

## 9. plan ที่เห็น กับสิ่งที่ทำ ต้องเป็นอันเดียวกัน

plan ตอนเช้า apply ตอนบ่าย ระหว่างนั้นมีคนแก้อย่างอื่น สิ่งที่เกิดจริงจะไม่เหมือนที่อ่าน ให้เก็บ plan เป็นไฟล์

```bash
terraform plan -out=tfplan
terraform apply tfplan        # ทำตามไฟล์นี้เป๊ะ ไม่ถามซ้ำ
```

ถ้ามีใคร apply แทรก ไฟล์นั้นใช้ไม่ได้อีก

```console
Error: Saved plan is stale

The given plan file can no longer be applied because the state was changed by
another operation after the plan was created.
```

error นี้เป็นเรื่องดี ให้ plan ใหม่แล้วอ่านใหม่ และอย่า commit ไฟล์ plan เพราะในนั้นมีค่าลับเป็นข้อความธรรมดาได้

## 10. พังกลางทาง

apply ไม่ใช่ transaction ถ้าชิ้นที่ 5 จาก 10 ล้ม ชิ้นที่ 1–4 ยังอยู่ และ**ไม่มีการย้อนกลับให้** วิธีไปต่อคือแก้ต้นเหตุแล้ว `plan` กับ `apply` ใหม่ มันทำต่อเฉพาะที่ขาด

ชิ้นที่สร้างได้ครึ่งเดียวถูกทำเครื่องหมาย **tainted** รอบหน้าจะลบแล้วสร้างใหม่ เพราะ Terraform ไม่แน่ใจว่ามันครบไหม

## 11. ลบทั้งหมด

```console
$ terraform destroy
Plan: 0 to add, 0 to change, 1 to destroy.
...
Destroy complete! Resources: 1 destroyed.
```

ลบเฉพาะของที่อยู่ใน state ไม่แตะของที่คนอื่นสร้าง ใช้ปิด lab ได้สบายใจ แต่ในระบบจริงแทบไม่มีใครรันคำสั่งนี้ ถ้าจะเลิกใช้ของชิ้นเดียว ให้ลบออกจากโค้ดแล้ว apply

## 12. error ที่เจอตอนเริ่ม

```console
Error: Unsupported argument

  on main.tf line 18, in resource "aws_s3_bucket" "notes":
  18:   bukcet = "lean-devops-notebook"

An argument named "bukcet" is not expected here. Did you mean "bucket"?
```

```console
Error: Invalid reference

  on main.tf line 18, in resource "aws_s3_bucket" "notes":
  18:   bucket = Lean_Notes
```

อันที่สองคือลืมใส่ `"..."` Terraform จึงคิดว่าเป็นการอ้างถึงอย่างอื่น error ของ Terraform บอกไฟล์ บรรทัด และมักบอกวิธีแก้ อ่านให้จบก่อนค้น

จับความผิดแบบนี้ได้โดยไม่ต้องต่อ AWS

```bash
terraform fmt         # จัดรูปแบบ
terraform validate    # ตรวจชื่อช่องและชนิดข้อมูล
```

## 13. Terraform หรือ OpenTofu

OpenTofu แยกออกมาเมื่อปี 2023 หลัง HashiCorp เปลี่ยน license ของ Terraform เป็น BUSL ซึ่งห้ามนำไปทำบริการแข่งกับ HashiCorp ตอนนี้ดูแลโดย Linux Foundation ภาษาและคำสั่งพื้นฐานเหมือนกัน เปลี่ยน `terraform` เป็น `tofu` module ของบทนี้ผ่าน test ด้วยทั้งสองตัวใน CI ความต่างที่เห็นชัดคือ OpenTofu [เข้ารหัส state ได้ในตัว](https://opentofu.org/docs/language/state/encryption/)

เรียนตัวไหนก็ได้ ถ้าจะสอบใบรับรองของ HashiCorp ให้ใช้ Terraform ใช้ภายในบริษัทตัวเองไม่ติดเรื่อง license ทั้งคู่

## 14. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ผลทุกอย่างในตอนนี้มาจากการรันจริงด้วย Terraform 1.17.3 และ AWS provider 6.75.0 กับ moto 5.2.7 ยังไม่ได้รันกับบัญชี AWS จริง เวลาที่ใช้สร้างจะนานกว่านี้มาก

## แบบฝึก

1. ทำข้อ 4–11 ด้วยตัวเอง พิมพ์เอง ไม่ copy
2. เพิ่ม bucket ใบที่สองในไฟล์เดียวกัน ก่อนรันให้เดาว่า plan จะขึ้นกี่รายการ
3. ลบ resource ใบที่สองออกจากไฟล์แล้ว plan เกิดอะไรขึ้น ทั้งที่ไม่ได้สั่ง destroy
4. รัน `terraform plan -detailed-exitcode; echo $?` ตอนไม่มีอะไรเปลี่ยน และตอนมี ได้เลขอะไร เอาไปใช้ใน CI ได้อย่างไร
5. **ทำให้พัง:** สร้าง bucket ชื่อหนึ่งด้วย `aws s3 mb` ก่อน แล้วเขียน Terraform สร้างชื่อเดียวกัน อ่าน error
6. **โจทย์ซ่อม:** เพื่อนส่ง plan มาให้ดู บรรทัดสุดท้ายเขียนว่า `1 to add, 3 to change, 1 to destroy` เพื่อนบอกว่า "แค่แก้ชื่อ" คุณถามอะไร

<details><summary>แนวตอบ</summary>

3\. ขึ้น `will be destroyed` การลบออกจากโค้ดแปลว่า "ไม่ต้องการแล้ว"

4\. 0 คือไม่มีอะไรเปลี่ยน, 2 คือมี, 1 คือ error ใช้ตั้งงานตรวจทุกคืนว่ามีใครแก้ของนอกโค้ดไหม

6\. ชิ้นที่ add กับ destroy คือชิ้นเดียวกันหรือไม่ (`-/+`) มันคืออะไร มีข้อมูลไหม และช่องไหนขึ้น `# forces replacement`
</details>

## เช็กความเข้าใจ

1. ต่างจากการเขียน script ด้วย AWS CLI ตรงไหน บอกสองข้อ
2. `-/+` ต่างจาก `~` อย่างไร และทำไมต้องกลัว
3. ทำไมต้อง commit `.terraform.lock.hcl` แต่ไม่ commit `.terraform/`
4. apply ล้มกลางทาง ของที่สร้างไปแล้วเป็นอย่างไร ต้องทำอะไรต่อ
5. ทำไมต้องใช้ `plan -out`

<details><summary>เฉลย</summary>

1. บอกผลลัพธ์แทนขั้นตอน รันซ้ำได้ เห็นล่วงหน้าว่าจะเกิดอะไร และรู้ว่าของจริงต่างจากโค้ดไหม
2. `~` แก้ในของเดิม `-/+` ลบของเดิมทิ้ง ข้อมูลข้างในหายและที่อยู่เปลี่ยน
3. lock file ทำให้ทุกคนได้ provider เดียวกัน ส่วน `.terraform/` ใหญ่และสร้างใหม่ได้จาก `init`
4. ยังอยู่ ไม่ย้อนให้ แก้ต้นเหตุแล้ว plan กับ apply ใหม่
5. ให้สิ่งที่ทำเป็นสิ่งเดียวกับที่คนอ่านและอนุมัติ
</details>

## อ่านต่อ

- [คำสั่ง plan](https://developer.hashicorp.com/terraform/cli/commands/plan)
- [Dependency lock file](https://developer.hashicorp.com/terraform/language/files/dependency-lock)
- [Terraform license FAQ](https://www.hashicorp.com/license-faq)

[← ภาพรวมบท 7](../07-iac.md) · [ถัดไป: 7.2 ภาษา HCL →](2-language.md)
