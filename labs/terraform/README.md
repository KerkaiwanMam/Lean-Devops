# Lab Terraform

ระบบของ[บทที่ 6](../../lessons/06-cloud.md) เขียนเป็นโค้ด ใช้กับ[บทที่ 7](../../lessons/07-iac.md) ทุกอย่างรันกับ **AWS จำลอง** ([moto](https://docs.getmoto.org/)) ในเครื่อง ไม่ต้องมีบัญชีและไม่มีค่าใช้จ่าย

**ต้องมี:** Docker, [Terraform](https://developer.hashicorp.com/terraform/install) 1.14 ขึ้นไป, [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) และพื้นที่ว่างราว 1 GB

```bash
./emulator.sh start
source env.sh          # ทำทุก terminal ที่เปิดใหม่
cd examples/first
terraform init
terraform plan
```

`env.sh` ตั้ง key ปลอมและชี้ทุกคำสั่งไปที่ `127.0.0.1` ถ้าลืม source แล้วเครื่องคุณมี key จริง Terraform จะไปที่ **AWS จริง** ตรวจด้วย `echo $AWS_ENDPOINT_URL`

| ที่ | ทำอะไร | ตอน |
|---|---|---|
| `examples/first` | bucket หนึ่งใบ | 7.1 |
| `examples/language` | subnet จาก `for_each` | 7.2 |
| `examples/state` | state ใน S3, lock และความลับ | 7.3 |
| `examples/change` | เปลี่ยนชื่อ, drift | 7.4 |
| `examples/adopt` | รับ network ที่ `labs/aws/up.sh` สร้างไว้เข้ามาดูแล | 7.4 |
| `modules/` | `network` และ `web` พร้อม test | 7.5–7.7 |
| `live/dev`, `live/prod` | ระบบจริงสองชุดจาก module เดียวกัน | 7.5, 7.6 |
| `ci/` | ตัวอย่าง pipeline สำหรับ AWS จริง และ script หยุดการลบ | 7.7 |
| `drills/` | [โจทย์ซ่อม 10 ข้อ](drills/README.md) | 7.8 |

CloudFormation (7.9) อยู่ใน [`labs/cloudformation`](../cloudformation) และ Ansible (7.10) อยู่ใน [`labs/ansible`](../ansible)

## ตรวจทั้งหมดเอง

ต้องมี Python และ `pip install 'moto[server]==5.2.7'` ไม่ต้องเปิด emulator ก่อน

```bash
./test.sh static      # fmt, validate
./test.sh modules     # terraform test ไม่ต้องต่ออะไรเลย
./test.sh live        # สร้างและลบ dev กับ prod
```

ชุดอื่น: `examples`, `state`, `adopt`, `drills`

## AWS จำลองต่างจากของจริงตรงไหน

- ไม่มีเครื่องหรือ network จริง เปิดเว็บตาม `url` ไม่ได้
- หลัง `apply` ของ `live/` แล้ว `plan` จะยังขึ้น 5 รายการ เพราะ moto ไม่จำค่าบางช่อง เช่น warmup ของ Auto Scaling group และคำอธิบายของกฎที่อ้าง security group  **อย่า apply ซ้ำ** มันจะรอ instance refresh ที่ moto ทำไม่ได้ ให้ `destroy` แล้วสร้างใหม่
- ไม่ตรวจสิทธิ์ IAM และไม่มี quota

## เปิดไม่ขึ้น

| อาการ | ลอง |
|---|---|
| `connection refused` ที่ port 5000 | ยังไม่ได้ `./emulator.sh start` |
| port 5000 ถูกใช้ (Mac ใช้กับ AirPlay) | `export EMULATOR_PORT=5001` แล้ว start และ source ใหม่ |
| `lookup 123456789012.127.0.0.1: no such host` | ยังไม่ได้ `source env.sh` ใน terminal นี้ |
| `text file busy` หรือ checksum ไม่ตรง | รัน `terraform init` พร้อมกันหลายที่ตอน cache ยังว่าง ลบ `.terraform` แล้ว init ทีละที่ |
| `NoSuchBucket` ตอน init | สร้าง bucket ของ state ก่อน ดู[ตอน 7.3](../../lessons/iac/3-state.md) |
