# 7.3 State: ความจำของ Terraform

**จบตอนนี้ทำได้:** เก็บ state ร่วมกันในทีมอย่างปลอดภัย ไม่ให้ความลับหลุด และกู้กลับเมื่อ state หายหรือ lock ค้าง

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [7.2](2-language.md) และ versioning ของ S3 จาก[ตอน 6.6](../aws/6-s3.md)

## 1. ทำไมต้องมี

ในโค้ดเขียนว่า `aws_vpc.main` ส่วนใน AWS มี VPC ชื่อ `vpc-e22c…` อยู่หลายอัน **อันไหนคือของเรา?** AWS ไม่รู้ โค้ดก็ไม่รู้ state คือที่ที่จดไว้

```console
$ cat terraform.tfstate
{
  "version": 4,
  "terraform_version": "1.17.3",
  "serial": 1,
  "lineage": "a127bfbc-18f2-a5c8-96ee-57fd47cebbc9",
  "resources": [ ... "aws_vpc" "main" → "vpc-e22c50024428e8208" ... ]
}
```

| ช่อง | คือ |
|---|---|
| `resources` | resource ในโค้ด ↔ ID จริง พร้อมค่าทุกช่องที่เห็นครั้งล่าสุด |
| `serial` | เพิ่มทีละหนึ่งทุกครั้งที่เปลี่ยน |
| `lineage` | รหัสประจำ state ชุดนี้ กันการเอาของคนละชุดมาทับกัน |

state หายไม่ได้แปลว่าของใน AWS หาย แต่แปลว่า Terraform **ลืมว่าของเหล่านั้นเป็นของมัน** แล้วจะพยายามสร้างใหม่ทั้งหมด

ห้ามแก้ไฟล์นี้ด้วยมือ มีคำสั่งให้ใช้

| คำสั่ง | ทำ |
|---|---|
| `terraform state list` | มีอะไรบ้าง |
| `terraform state show aws_vpc.main` | ค่าทุกช่องของชิ้นเดียว |
| `terraform state pull` | ดึงทั้งไฟล์มาดู |

## 2. เก็บในเครื่องตัวเองไม่พอ

ค่าเริ่มต้นคือไฟล์ `terraform.tfstate` ในโฟลเดอร์ มีสามปัญหาเมื่อทำงานเป็นทีม

1. เพื่อนไม่มีไฟล์นี้ เขารัน `apply` แล้วได้ของซ้ำอีกชุด
2. สองคนรันพร้อมกัน คนหลังเขียนทับคนแรก
3. โน้ตบุ๊กพัง ความจำหายหมด

**commit เข้า Git ไม่ใช่คำตอบ** เพราะในไฟล์มีความลับเป็นข้อความธรรมดา (ข้อ 5) และ Git ไม่ห้ามสองคนทำพร้อมกัน

## 3. เก็บใน S3

```hcl
terraform {
  backend "s3" {
    bucket       = "lean-devops-tfstate"
    key          = "examples/state.tfstate"
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

ต้องมี bucket ก่อน Terraform จึงเก็บ state ได้ ปัญหาไก่กับไข่นี้แก้ด้วยการสร้าง bucket นี้ด้วยมือครั้งเดียว

```bash
aws s3 mb s3://lean-devops-tfstate
aws s3api put-bucket-versioning --bucket lean-devops-tfstate \
  --versioning-configuration Status=Enabled
```

**versioning ต้องเปิดก่อนใช้** มันคือทางกู้คืนทางเดียวในข้อ 7 ของจริงให้ปิดการเข้าถึงสาธารณะและจำกัดคนอ่านด้วย

ย้าย state ที่มีอยู่แล้วในเครื่องขึ้นไป เพิ่ม block ข้างบนแล้วรัน

```console
$ terraform init -migrate-state
Do you want to copy existing state to the new backend?
  Enter a value: yes

Successfully configured the backend "s3"!

$ terraform plan
No changes. Your infrastructure matches the configuration.
```

plan ต้องว่าง ถ้าขึ้นว่าจะสร้างใหม่ทั้งหมด แปลว่า state ไม่ได้ย้ายมาด้วย **อย่า apply**

ใช้ variable ใน block `backend` ไม่ได้ เพราะ Terraform อ่านส่วนนี้ก่อนอย่างอื่น ค่าที่ต่างกันให้ส่งตอน `init -backend-config=...`

## 4. Lock: ทีละคน

[`examples/state`](../../labs/terraform/examples/state) มีทรัพยากรที่หน่วงเวลาไว้ให้เห็น lock เปิดสอง terminal

```bash
# terminal 1
terraform apply -auto-approve -var=slow=20
# terminal 2 ระหว่างที่อันแรกยังไม่จบ
terraform apply
```

```console
Error: Error acquiring the state lock

... StatusCode: 412 ... api error PreconditionFailed
Lock Info:
  ID:        dd472161-57bf-6e59-14f9-78738d0d8263
  Path:      lean-devops-tfstate/examples/state.tfstate
  Operation: OperationTypeApply
  Who:       root@vm
  Created:   2027-01-01 17:44:44 UTC
```

lock คือไฟล์อีกหนึ่งไฟล์ในที่เดียวกัน

```console
$ aws s3 ls s3://lean-devops-tfstate/examples/
2027-01-01 17:44:41       3808 state.tfstate
2027-01-01 17:44:44        218 state.tfstate.tflock
```

Terraform เขียนไฟล์นี้ด้วยเงื่อนไขว่า "เขียนได้ต่อเมื่อยังไม่มี" S3 รับประกันว่ามีคนเดียวที่ทำสำเร็จ คนที่สองได้ 412

ใน CI ให้รอแทนที่จะล้มทันที

```bash
terraform apply -lock-timeout=5m
```

> **บทความเก่าให้สร้าง DynamoDB table** วิธีนั้น [deprecated แล้ว](https://developer.hashicorp.com/terraform/language/backend/s3#state-locking) ใช้ `use_lockfile = true` แทน ไม่ต้องมี table ถ้าเจอใน repo เก่า ใส่ทั้งสองแบบพร้อมกันช่วงย้ายได้

### Lock ค้าง

ฆ่า process กลางทาง (หรือ CI runner หมดเวลา) lock จะค้าง

```console
$ terraform force-unlock dd472161-57bf-6e59-14f9-78738d0d8263
Terraform state has been successfully unlocked!
```

ก่อนสั่ง **ถามคนใน `Who` ก่อนว่ายังรันอยู่ไหม** ดูเวลาใน `Created` ประกอบ ปลดทั้งที่เขายังทำงานอยู่เท่ากับไม่มี lock หลังปลดให้ `plan` ทันที เพราะงานที่ถูกฆ่าอาจทำไปแล้วครึ่งทาง

อย่าใช้ `-lock=false` เพื่อให้ผ่าน

## 5. ความลับใน state

ใช้ `sensitive = true` แล้วหน้าจอขึ้นว่า `(sensitive value)` ดูปลอดภัย ลองเปิดไฟล์

```hcl
variable "db_password" {
  type      = string
  sensitive = true
}

resource "aws_ssm_parameter" "stored" {
  name  = "/demo/stored"
  type  = "SecureString"
  value = var.db_password
}
```

```console
$ terraform state pull | grep '"value"'
            "value": "hunter2-stored",
```

**`sensitive` ซ่อนแค่หน้าจอ** ในไฟล์เป็นข้อความธรรมดา ใครอ่าน state ได้ก็ได้รหัสผ่านทุกตัว

ทางแก้เรียงตามที่ควรเลือก

**ก. ให้ AWS สร้างและเก็บรหัสเอง** Terraform ไม่เคยเห็น

```hcl
resource "aws_db_instance" "main" {
  manage_master_user_password = true   # RDS สร้างรหัสไว้ใน Secrets Manager
}
```

**ข. ค่าแบบ write-only** ส่งถึง AWS แต่ไม่ถูกบันทึก (Terraform 1.11 ขึ้นไป และ provider ต้องมีช่อง `_wo`)

```hcl
variable "db_password_ephemeral" {
  type      = string
  ephemeral = true
}

resource "aws_ssm_parameter" "not_stored" {
  name             = "/demo/not-stored"
  type             = "SecureString"
  value_wo         = var.db_password_ephemeral
  value_wo_version = 1
}
```

```console
$ terraform state pull | grep value_wo
            "has_value_wo": true,
            "value_wo": null,
            "value_wo_version": 1,

$ aws ssm get-parameter --name /demo/not-stored --with-decryption --query Parameter.Value
"hunter2-ephemeral"
```

AWS ได้ค่าจริง แต่ state เป็น `null` ราคาที่จ่ายคือ Terraform ไม่รู้ว่าค่าเปลี่ยน ต้องเพิ่มเลข `value_wo_version` เองทุกครั้งที่เปลี่ยนรหัส

| | หน้าจอ | ไฟล์ plan | state |
|---|---|---|---|
| ไม่ทำอะไร | เห็น | เห็น | เห็น |
| `sensitive` | ซ่อน | เห็น | เห็น |
| `ephemeral` + `_wo` | ซ่อน | ไม่มี | ไม่มี |

ไม่ว่าเลือกแบบไหน **ให้ถือว่า state เป็นความลับเสมอ** เข้ารหัส จำกัดสิทธิ์อ่าน และถ้าเคยหลุด ต้องเปลี่ยนรหัสทุกตัวในนั้น ลบไฟล์อย่างเดียวไม่พอ

## 6. แบ่ง state ให้เล็ก

state เดียวคลุมทุกอย่างแปลว่า แก้ tag ของแอปก็ต้องถือ lock ของ database และพลาดครั้งเดียวโดนทั้งบริษัท แบ่งตาม

- **environment** dev กับ prod แยกกันเสมอ
- **ความถี่ที่เปลี่ยน** network ปีละครั้ง แอปวันละสิบครั้ง
- **ทีมที่ดูแล**

แต่แบ่งละเอียดไปก็ต้อง apply หลายที่ตามลำดับ เริ่มจากแยก environment ก่อน แล้วค่อยแยก network กับแอปเมื่อเริ่มติดขัด

ถ้าต้องใช้ค่าข้าม state เช่น VPC ID ให้เขียนลง SSM Parameter แล้วอีกฝั่งอ่านด้วย `data` ดีกว่า `terraform_remote_state` ซึ่งต้องให้สิทธิ์อ่าน state ทั้งไฟล์รวมความลับด้วย

## 7. state หาย: ซ้อมให้เคยทำ

ลบไฟล์ state จาก S3 แล้วลองทำงานต่อ

```console
$ aws s3 rm s3://lean-devops-tfstate/lost/terraform.tfstate
$ terraform plan
  # aws_iam_role.app will be created
  # aws_vpc.main will be created
Plan: 2 to add, 0 to change, 0 to destroy.
```

**นี่คืออาการของ state หาย: โค้ดไม่ได้เปลี่ยน แต่จะสร้างใหม่ทั้งหมด** ให้หยุดตรงนี้ ถ้าเผลอ apply ต่อ

```console
aws_vpc.main: Creation complete after 0s [id=vpc-8219cf603c8f39def]
Error: creating IAM Role (lost-app): ... StatusCode: 409 ... EntityAlreadyExists
```

ของที่ชื่อซ้ำไม่ได้จะ error ส่วนของที่ซ้ำได้อย่าง VPC จะ**เพิ่มมาอีกอันเงียบ ๆ** และเสียเงินต่อไปโดยไม่มีใครรู้

กู้จากเวอร์ชันเก่า

```bash
aws s3api list-object-versions --bucket lean-devops-tfstate \
  --prefix lost/terraform.tfstate \
  --query 'Versions[].[VersionId,LastModified,Size,IsLatest]' --output text
aws s3api get-object --bucket lean-devops-tfstate --key lost/terraform.tfstate \
  --version-id <เวอร์ชันก่อนหาย> good.tfstate
terraform state push good.tfstate
```

```console
Failed to write state: cannot import state with lineage "5450e36e-…"
over unrelated state with lineage "fa7a1e9e-…"
```

`lineage` ทำหน้าที่ของมัน เพราะการ apply ที่พลาดเมื่อครู่สร้าง state ชุดใหม่ขึ้นมาแล้ว มันจึงไม่ยอมให้ทับ ถ้าแน่ใจว่าไฟล์ที่ถือคือของถูก

```console
$ terraform state push -force good.tfstate
$ terraform plan
No changes. Your infrastructure matches the configuration.
```

จบด้วย plan ที่ว่างถึงจะถือว่ากู้สำเร็จ แต่ VPC ที่เผลอสร้างเกินยังอยู่ ไม่อยู่ใน state ไหนเลย ต้องหาและลบเอง `default_tags` ช่วยตรงนี้ ค้นด้วย tag แล้วเทียบกับ `terraform state list`

> **ก่อนทำอะไรกับ state ให้สำรองก่อน** `terraform state pull > backup-$(date +%F-%H%M).tfstate` แล้วลบทิ้งเมื่อเสร็จ เพราะมีความลับอยู่ข้างใน

## 8. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

lock, การย้าย backend, ความลับใน state, state หาย และการกู้ รันจริงทั้งหมดกับ S3 จำลอง บน S3 จริงยังไม่ได้ลอง และ `encrypt = true` ตรวจได้แค่ว่าส่งคำสั่งไป ไม่ได้พิสูจน์ว่าเข้ารหัสจริง

## แบบฝึก

1. สร้าง bucket แล้ว apply `examples/state` ต้องตั้ง `TF_VAR_db_password` และ `TF_VAR_db_password_ephemeral` ก่อน
2. ทำ lock ให้ชนกัน แล้วลอง `-lock-timeout=60s`
3. ฆ่า apply กลางทางด้วย `kill -9` แล้วปลด lock
4. เอาโปรเจกต์จากตอน 7.1 ย้าย state ขึ้น S3
5. **ทำให้พัง:** ทำข้อ 7 ทั้งหมด ลบ state, กู้กลับ แล้วหา VPC ที่เกินมา
6. **โจทย์ซ่อม:** ทำ[ข้อ 9 และ 10](../../labs/terraform/drills/README.md)

<details><summary>แนวตอบข้อ 5: หา VPC ที่เกิน</summary>

```bash
comm -13 \
  <(terraform state pull | grep -o 'vpc-[0-9a-f]*' | sort -u) \
  <(aws ec2 describe-vpcs --filters Name=tag:Name,Values=lost \
      --query 'Vpcs[].VpcId' --output text | tr '\t' '\n' | sort)
```
</details>

## เช็กความเข้าใจ

1. `plan` ขึ้นว่าจะสร้างทุกอย่างใหม่ ทั้งที่ไม่มีใครแก้โค้ด เกิดอะไรขึ้นได้บ้าง
2. ทำไม `sensitive = true` ไม่พอ
3. เจอ lock ค้าง ต้องตรวจอะไรก่อน `force-unlock`
4. `lineage` ป้องกันอะไร
5. ทำไมไม่รวม dev กับ prod ไว้ใน state เดียว

<details><summary>เฉลย</summary>

1. state หายหรือชี้ผิด key ผิด workspace หรือผิดบัญชี ห้าม apply จนกว่าจะรู้
2. ซ่อนแค่หน้าจอ ใน state และไฟล์ plan ยังเป็นข้อความธรรมดา
3. คนใน `Who` ยังรันอยู่ไหม และ `Created` นานแค่ไหนแล้ว
4. การเอา state ของระบบอื่นมาทับ
5. พลาดใน dev กระทบ prod ได้ และให้สิทธิ์แยกกันไม่ได้
</details>

## อ่านต่อ

- [State](https://developer.hashicorp.com/terraform/language/state)
- [S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3)
- [Manage sensitive data](https://developer.hashicorp.com/terraform/language/manage-sensitive-data)

[← 7.2](2-language.md) · [ถัดไป: 7.4 เปลี่ยนของที่มีอยู่แล้ว →](4-change.md)
