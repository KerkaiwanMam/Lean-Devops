# 7.8 ไล่ปัญหา Terraform และโจทย์ซ่อม 10 ข้อ

**จบตอนนี้ทำได้:** แยกได้ว่าปัญหาอยู่ที่โค้ด, state, provider หรือ AWS แล้วแก้โดยไม่ทำให้แย่ลง

**เวลา:** ประมาณ 1 ชั่วโมง + โจทย์ 3 ชั่วโมง · **ต้องรู้ก่อน:** 7.1–7.7

## 1. ถามก่อนว่าล้มขั้นไหน

```mermaid
flowchart TD
  A{ล้มตอนไหน} -->|init| B[เวอร์ชัน, network, backend, lock file]
  A -->|validate| C[โค้ด]
  A -->|plan| D{ข้อความพูดถึงอะไร}
  A -->|apply| E[AWS ปฏิเสธ: อ่าน StatusCode]
  A -->|สำเร็จ แต่ plan ไม่เคยว่าง| F[โค้ดกับของจริงตกลงกันไม่ได้]
  D -->|lock| G[ตอน 7.3]
  D -->|unknown, for_each| C
  D -->|403, credential| H[กำลังเป็นใคร]
```

| ล้มที่ | ของจริงเปลี่ยนไปหรือยัง |
|---|---|
| init, validate, plan | ยัง ลองใหม่ได้สบายใจ |
| apply | **เปลี่ยนไปบางส่วนแล้ว** ต้อง plan ใหม่ก่อนทำอะไรต่อ |

## 2. สามคำสั่งแรก

```bash
aws sts get-caller-identity     # กำลังเป็นใคร ในบัญชีไหน
terraform version               # เวอร์ชันตรงกับที่ทีมใช้ไหม
terraform state list | head     # state ที่เห็นคือชุดที่คิดไหม
```

เรื่องประหลาดจำนวนมากจบตั้งแต่ตรงนี้ เช่น อยู่ผิดโฟลเดอร์ หรือ `AWS_PROFILE` ค้างจากงานอื่น

## 3. อ่าน error ของ AWS

error ยาว ๆ มีสามส่วนที่ต้องดู

```text
Error: creating IAM Role (drill-app): operation error IAM: CreateRole,
       https response error StatusCode: 409, RequestID: …, EntityAlreadyExists: …
                           ▲ เรียกอะไร          ▲ เลข            ▲ รหัส
  with aws_iam_role.app,
  on main.tf line 14                          ◄ ชิ้นไหนในโค้ด
```

| เลข / รหัส | แปลว่า | ทำอะไร |
|---|---|---|
| 403 `AccessDenied`, `UnauthorizedOperation` | สิทธิ์ไม่พอ | ดูว่าขาด action ไหน ([ตอน 6.2](../aws/2-iam.md)) |
| 409 `…AlreadyExists` | มีอยู่แล้ว แต่ไม่อยู่ใน state | import หรือเปลี่ยนชื่อ |
| 404 `…NotFound` | มีคนลบไปแล้ว หรือผิด region | plan ใหม่ |
| `DependencyViolation` | ยังมีของอื่นใช้อยู่ | หาของที่สร้างนอก Terraform ใน VPC นั้น |
| `LimitExceeded`, `VcpuLimitExceeded` | quota เต็ม | ขอเพิ่ม ใช้เวลา อย่ารอวันปล่อย |
| `Throttling` | เรียกถี่ไป | provider ลองใหม่ให้เอง ถ้ายังไม่ไหวใช้ `-parallelism=5` |

ถ้า error สั้นเกินไป เปิด log

```bash
TF_LOG=DEBUG TF_LOG_PATH=debug.log terraform plan
grep "HTTP Response Received" debug.log \
  | grep -oE 'rpc.method="?[A-Za-z0-9]+[/ ][A-Za-z]+|http.response.status_code=[0-9]+' | tail
```

**log มี header และข้อมูลที่เป็นความลับ** อย่าแปะทั้งไฟล์ลงใน issue หรือ chat

## 4. error ที่ทุกคนเจอสักครั้ง

### `Cycle`

```console
Error: Cycle:
  aws_security_group.lb
  aws_security_group.app
```

A รอ B และ B รอ A แก้โดยแยกส่วนที่อ้างถึงกันออกมาเป็น resource ที่สาม

### `Invalid for_each argument`

```console
  30:   for_each = toset([for subnet in aws_subnet.this : subnet.id])

The "for_each" set includes values derived from resource attributes that
cannot be determined until apply
```

key ของ `for_each` ต้องรู้ตั้งแต่ plan ID ยังไม่มี ให้ใช้ชื่อเป็น key แล้วหยิบ ID จาก value: `for_each = aws_subnet.this` ข้อความแนะนำ `-target` ซึ่งแก้ได้แค่ครั้งเดียว ครั้งหน้าที่สร้างใหม่ทั้งระบบจะพังอีก

### plan ไม่เคยว่าง

apply สำเร็จทุกครั้ง แต่ครั้งต่อไปก็ยังมีการเปลี่ยนแปลงเดิม สาเหตุที่พบได้

- ใช้ `timestamp()` หรือค่าที่เปลี่ยนทุกครั้ง
- AWS แปลงค่าที่เราเขียน เช่นเรียง JSON ใหม่ → เขียนให้ตรงกับที่ AWS คืน
- มีเจ้าของสองคน เช่น Auto Scaling ปรับจำนวน หรือสอง state ดูแลของชิ้นเดียวกัน → เลือกเจ้าของคนเดียว

plan ที่ไม่ว่างจนชินตาเป็นอันตราย เพราะวันที่มีของจริงโผล่มาจะไม่มีใครอ่าน

### `Provider produced inconsistent result after apply`

provider ตอบไม่ตรงกับที่ plan ไว้ มักเป็นความผิดของ provider หรือ AWS ยังไม่เห็นของที่เพิ่งสร้าง plan ใหม่อีกครั้งมักผ่าน ถ้าไม่ผ่าน ค้นใน issue ของ provider แล้วลองเปลี่ยนเวอร์ชัน

### ลบค้าง

VPC ลบไม่ได้เพราะยังมี network interface ที่ใครบางคนสร้างไว้

```bash
aws ec2 describe-network-interfaces --filters Name=vpc-id,Values=<vpc-id> \
  --query 'NetworkInterfaces[].[NetworkInterfaceId,Description,Status]' --output table
```

ช่อง `Description` บอกว่าใครเป็นเจ้าของ

## 5. ห้ามทำตอนตกใจ

| อย่า | เพราะ | ทำแทน |
|---|---|---|
| ลบไฟล์ state แล้วเริ่มใหม่ | ของเดิมกลายเป็นกำพร้า | กู้จาก versioning |
| `-lock=false` ให้ผ่าน | สองคนเขียนทับกัน | หาว่าใครถือ lock |
| `state rm` ให้ error หาย | ครั้งหน้าจะสร้างซ้ำ | หาสาเหตุ |
| apply ทั้งที่ plan มีบรรทัดที่อธิบายไม่ได้ | | ถามให้รู้ก่อน |
| แก้ state ด้วย editor | พังทั้งชุด | `moved`, `import`, `removed` |

## 6. โจทย์ซ่อม 10 ข้อ

```bash
cd labs/terraform && ./emulator.sh start && source env.sh && cd drills
./drill.sh start 1
```

รายการอยู่ใน [`drills/README.md`](../../labs/terraform/drills/README.md) ให้ทำโดยไม่ดูใบ้ก่อน จับเวลาข้อละไม่เกิน 15 นาที ทุกครั้งจดสามอย่าง: อาการ, คำสั่งที่ทำให้รู้สาเหตุ, วิธีกันไม่ให้เกิดอีก

| ข้อ | ใบ้ | อ่าน |
|---|---|---|
| 1 | ชื่อในโค้ดกับชื่อที่อ้าง | 7.2 |
| 2 | Terraform ไม่รู้ว่าเป็นชิ้นเดิม | 7.4 |
| 3 | เปลี่ยนวิธีเรียกชื่อ แล้วบอกว่าใครเป็นใคร รวมถึงคนที่จะลบ | 7.2, 7.4 |
| 4 | แยกกฎออกจาก group | 7.6 |
| 5 | อะไรรู้ค่าตั้งแต่ plan | 7.2 |
| 6 | หาค่าที่เปลี่ยนทุกครั้ง | 7.8 |
| 7 | ของมีอยู่แล้ว | 7.4 |
| 8 | ประกาศว่ามีแค่นี้เท่านั้น | 7.4 |
| 9 | ส่งไปแต่ไม่จด ต้องแก้สองที่ | 7.3 |
| 10 | ดู `Who` และ `Created` แล้วตัดสินใจ | 7.3 |

<details><summary>เฉลยแบบย่อ (โค้ดเต็มอยู่ใน <code>fixed.tf</code> ของแต่ละข้อ)</summary>

1. `aws_vpc.this` ไม่มี ต้องเป็น `aws_vpc.main`
2. เพิ่ม `moved` จาก `aws_subnet.db` ไป `aws_subnet.database`
3. `for_each = toset(var.users)` พร้อม `moved` สามก้อน **รวม alice ด้วย** ถ้าไม่บอกว่า `this[0]` คือ alice ก็ยังผ่าน เพราะเธอจะถูกลบอยู่ดี แต่บอกครบอ่านง่ายกว่าและ plan ขึ้นชื่อถูก
4. เปลี่ยน `ingress`/`egress` ใน group เป็น `aws_vpc_security_group_*_rule`
5. `for_each = aws_subnet.this` แล้วใช้ `each.value.id`
6. ลบ `timestamp()` อยากรู้ว่าแก้เมื่อไรให้ดูจาก Git
7. `import { to = aws_iam_role.app  id = "drill-app" }`
8. `aws_vpc_security_group_rules_exclusive`
9. เพิ่ม `ephemeral = true` ที่ variable และใช้ `value_wo` กับ `value_wo_version` แล้วเปลี่ยน key ตัวนั้นทิ้ง เพราะเคยหลุดไปแล้ว
10. `terraform force-unlock` หลังยืนยันว่า runner นั้นตายแล้ว
</details>

## 7. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

โจทย์ทั้ง 10 ข้อ CI ยืนยันว่าพังก่อนแก้และผ่านหลังแก้ error ในข้อ 4 ยกเว้น `Provider produced inconsistent result` ที่เจอโดยบังเอิญตอนทดลองตอน 7.2 มาจากโจทย์เหล่านี้ ส่วนตารางรหัส error และการลบค้างมาจากเอกสารและความรู้ทั่วไป ตัวจำลองไม่มี quota และไม่ throttle จึงไม่ได้ลองเอง

## แบบฝึก

1. ทำโจทย์ครบ 10 ข้อ
2. ทำซ้ำข้อที่เกินเวลาในอีกหนึ่งสัปดาห์
3. เปิด `TF_LOG=DEBUG` กับ `examples/first` หลัง apply แล้ว แล้วนับว่า plan ของ bucket ใบเดียวเรียก API กี่ครั้ง ใบ้: นับบรรทัด `HTTP Request Sent`
4. **ทำให้พัง:** สร้างโจทย์ข้อ 11 จากปัญหาที่เคยเจอเอง ใส่ `broken.tf` กับ `fixed.tf` แล้วรัน `drill.sh`
5. **โจทย์ซ่อม:** CI ขึ้น `Error acquiring the state lock` ทุกเช้าวันจันทร์ ไล่อย่างไร

<details><summary>แนวตอบข้อ 3 และ 5</summary>

ข้อ 3: ของเราได้ 16 ครั้ง นี่คือเหตุผลที่ plan ของ state ใหญ่ช้า และเป็นอีกเหตุผลที่แบ่ง state ให้เล็ก

ข้อ 5: ดู `Who` และ `Created` ว่าเป็นงานเดิมทุกครั้งไหม ถ้าเป็นงานสุดสัปดาห์ที่ถูกตัดเพราะหมดเวลา ให้ดู `timeout-minutes` และ `cancel-in-progress` ต้นเหตุคืองานที่ถูกฆ่า ไม่ใช่ lock การตั้ง `force-unlock` อัตโนมัติคือการซ่อนปัญหา
</details>

## เช็กความเข้าใจ

1. apply ล้มกลางทาง สิ่งแรกที่ทำคืออะไร
2. 409 `AlreadyExists` บอกอะไรเกี่ยวกับ state
3. plan ขึ้นการเปลี่ยนแปลงเดิมทุกครั้งหลัง apply เป็นเพราะอะไรได้บ้าง
4. ทำไม `-target` ตามที่ error แนะนำไม่ใช่ทางแก้

<details><summary>เฉลย</summary>

1. plan ใหม่เพื่อดูว่าอะไรทำไปแล้วและเหลืออะไร
2. ของมีอยู่จริงแต่ state ไม่รู้จัก อาจสร้างด้วยมือ หรือ state หาย
3. ค่าที่เปลี่ยนทุกครั้ง, AWS แปลงค่า หรือมีเจ้าของสองคน
4. ผ่านแค่ครั้งนี้ สร้างระบบใหม่จากศูนย์จะพังอีก ต้องแก้ที่ key
</details>

## อ่านต่อ

- [Debugging Terraform](https://developer.hashicorp.com/terraform/internals/debugging)
- [terraform force-unlock](https://developer.hashicorp.com/terraform/cli/commands/force-unlock)

[← 7.7](7-test-ci.md) · [ถัดไป: 7.9 CloudFormation →](9-cloudformation.md)
