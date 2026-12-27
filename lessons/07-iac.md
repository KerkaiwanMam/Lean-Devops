# บทที่ 7: Infrastructure as Code

**เป้าหมาย:** สร้าง แก้ และลบระบบทั้งชุดจากโค้ดที่ผ่าน review

## 7.1 เลือกเครื่องมือให้ตรงงาน

| งาน | เครื่องมือ | วิธีคิด |
|---|---|---|
| สร้างทรัพยากร cloud | Terraform หรือ OpenTofu | บอกสภาพที่ต้องการ เครื่องมือคำนวณส่วนต่าง |
| ตั้งค่าภายในเครื่อง | Ansible | รันงานตามลำดับผ่าน SSH ไม่ต้องลง agent |

**Terraform กับ OpenTofu:** OpenTofu แยกออกมาหลัง HashiCorp เปลี่ยน Terraform ไปใช้ license BUSL ปัจจุบันอยู่กับ Linux Foundation และเข้ารหัส state ในตัวได้ ([OpenTofu](https://opentofu.org/docs/language/state/encryption/)) แนวคิดพื้นฐานและภาษา HCL แทบเหมือนกัน เรียนตัวใดก็ได้ ถ้าจะสอบใบรับรองให้ใช้ Terraform

## 7.2 วงจรการทำงาน

```bash
terraform fmt -check
terraform init
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

**อ่าน plan ทุกบรรทัดก่อน apply** โดยเฉพาะ `-/+` หรือ "must be replaced" ซึ่งหมายถึงลบแล้วสร้างใหม่ ถ้าเป็น database ข้อมูลอาจหาย

## 7.3 State: เรื่องที่พลาดกันมากที่สุด

state เก็บความเชื่อมโยงระหว่างสิ่งที่เขียนในโค้ดกับของจริงบน cloud ([HashiCorp](https://developer.hashicorp.com/terraform/language/state))

- **เก็บแบบ remote** พร้อม locking เพื่อไม่ให้สองคน apply ชนกัน
- **ห้าม commit เข้า Git** state เก็บค่าลับเป็น plain text การใส่ `sensitive = true` แค่ซ่อนจากหน้าจอ
- เข้ารหัส จำกัดคนเข้าถึง และเปิด versioning ของ bucket ไว้กู้คืน
- ค่าที่ไม่ควรถูกบันทึกเลย ให้ใช้ ephemeral values ([คู่มือข้อมูลลับ](https://developer.hashicorp.com/terraform/language/manage-sensitive-data))

```hcl
terraform {
  required_version = ">= 1.11"

  backend "s3" {
    bucket       = "my-tfstate-bucket"
    key          = "devops-lab/terraform.tfstate"
    region       = "ap-southeast-1"
    encrypt      = true
    use_lockfile = true
  }
}
```

บทความเก่ามักให้สร้าง DynamoDB table ไว้ทำ lock ปัจจุบันวิธีนั้น deprecated แล้ว ให้ใช้ `use_lockfile` ([S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3))

## 7.4 เทคนิคที่ต้องทำเป็น

- **Module** รวมสิ่งที่ใช้ซ้ำ แต่อย่ารีบสร้าง รอให้มีของซ้ำจริงสัก 2–3 ที่
- **แยก state** ตาม environment และตามอัตราการเปลี่ยน เช่น network แยกจากแอป เพื่อจำกัดความเสียหาย
- **Drift** คือของจริงไม่ตรงกับโค้ด มักเกิดจากมีคนแก้มือ ตรวจด้วย `plan` ตามเวลา
- **Import** นำของที่มีอยู่แล้วเข้ามาดูแล
- **ใน CI** ให้แสดง `plan` ใน PR และ `apply` หลัง merge เท่านั้น

## 7.5 Ansible และ idempotency

**Idempotent** คือรันกี่ครั้งก็ได้ผลเหมือนเดิม module ส่วนใหญ่ตรวจก่อนว่าอยู่ในสภาพที่ต้องการแล้วหรือยัง แต่ `command` และ `shell` จะรันซ้ำทุกครั้ง เว้นแต่กำหนดเงื่อนไข เช่น `creates` ([Ansible](https://docs.ansible.com/projects/ansible/latest/playbook_guide/playbooks_intro.html))

ถ้าใช้ container เป็นหลัก จะใช้ Ansible น้อยลง เรียนพอเขียน playbook ได้ก็พอ

## Lab

1. เขียนระบบของบท 6 ด้วย Terraform แล้ว `destroy` และ `apply` ใหม่ทั้งหมด
2. ย้าย state ไป S3 พร้อม locking
3. ให้ CI แสดง `plan` ใน PR ผ่าน OIDC
4. เขียน Ansible playbook ติดตั้ง Docker บนเครื่องหนึ่ง รันครั้งที่สองต้องได้ `changed=0`
5. **ทำให้พัง:** แก้ security group ผ่านหน้า console แล้วดูว่า `plan` แจ้งอะไร จากนั้น apply จากสอง terminal พร้อมกันเพื่อดู lock ทำงาน

**ผ่านเมื่อ** ลบทั้งหมดแล้วสร้างกลับได้โดยไม่แตะหน้า console

## เช็กความเข้าใจ

1. ทำไมห้ามเก็บ state ใน Git
2. plan แสดง `-/+` ที่ database ควรทำอะไร
3. ทำไม `shell: echo x >> file` ใน Ansible จึงไม่ idempotent

<details><summary>เฉลย</summary>

1. มีค่าลับเป็น plain text และ Git ไม่มี locking จึงเกิดการทับกันได้
2. หยุดก่อน หาว่า argument ไหนบังคับให้สร้างใหม่ สำรองข้อมูล และหาวิธีที่ไม่ต้องลบ
3. รันทุกครั้งก็เพิ่มบรรทัดทุกครั้ง ควรใช้ `lineinfile`
</details>

## แหล่งเรียน

- [Terraform tutorials สำหรับ Associate 004](https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-study-004): เรียงตามหัวข้อสอบ
- [Terraform style guide](https://developer.hashicorp.com/terraform/language/style)
- [Ansible: Getting started](https://docs.ansible.com/projects/ansible/latest/getting_started/index.html)

[← ก่อนหน้า](06-cloud.md) · [ถัดไป: Kubernetes →](08-kubernetes.md)
