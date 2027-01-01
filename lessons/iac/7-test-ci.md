# 7.7 ทดสอบและส่งผ่าน CI

**จบตอนนี้ทำได้:** จับข้อผิดพลาดก่อนถึง AWS ด้วยการตรวจห้าชั้น และออกแบบ pipeline ที่คนเห็น plan ก่อนทุกครั้ง โดยไม่มี key ถาวรอยู่ใน GitHub

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [7.6](6-aws-system.md), [5.7 ความปลอดภัยของ pipeline](../cicd/7-security.md) และ [6.2 IAM](../aws/2-iam.md)

## 1. ห้าชั้น จากถูกไปแพง

| ชั้น | คำสั่ง | จับอะไร | ต้องต่อ AWS |
|---|---|---|---|
| 1 รูปแบบ | `terraform fmt -check -recursive` | จัดหน้าไม่ตรงกัน | ไม่ |
| 2 ภาษา | `terraform validate` | ชื่อช่องผิด ชนิดผิด | ไม่ |
| 3 นิสัยไม่ดี | `tflint`, `checkov` | ลืมระบุเวอร์ชัน, disk ไม่เข้ารหัส | ไม่ |
| 4 ตรรกะ | `terraform test` | module สร้างของผิดรูป | ไม่ ถ้าใช้ mock |
| 5 ของจริง | `terraform plan` | ผลกับระบบที่มีอยู่ | ใช่ |

สี่ชั้นแรกรันได้ในเครื่องภายในหนึ่งนาที

## 2. terraform test

ไฟล์ `.tftest.hcl` แต่ละ `run` คือหนึ่งกรณี ([`network.tftest.hcl`](../../labs/terraform/modules/network/tests/network.tftest.hcl))

```hcl
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["ap-southeast-1a", "ap-southeast-1b", "ap-southeast-1c"]
    }
  }
}

run "subnets_do_not_overlap" {
  command = plan

  variables {
    zone_count = 3
  }

  assert {
    condition = length(distinct(concat(
      [for subnet in aws_subnet.public : subnet.cidr_block],
      [for subnet in aws_subnet.private : subnet.cidr_block],
    ))) == 6
    error_message = "ช่วง IP ซ้ำกัน"
  }
}
```

`mock_provider` ทำให้ไม่มีการคุยกับ AWS เลย ค่าที่ AWS จะเป็นคนกำหนดถูกแต่งขึ้นมา

```console
$ cd modules/network && terraform init && terraform test
tests/network.tftest.hcl... in progress
  run "two_zones_by_default"... pass
  run "subnets_do_not_overlap"... pass
  run "private_has_no_way_out"... pass
  run "rejects_small_cidr"... pass

Success! 4 passed, 0 failed.
```

สองวินาที ลองแก้ module ให้ private เริ่มนับที่ 1 เหมือน public

```console
Error: Test assertion failed

  on tests/network.tftest.hcl line 36, in run "subnets_do_not_overlap":
    │ - 3
    │ + 6

ช่วง IP ซ้ำกัน

Failure! 3 passed, 1 failed.
```

`validate` ไม่เห็นข้อผิดพลาดนี้ และ plan ก็ไม่เห็น เพราะ AWS เป็นคนเดียวที่รู้ว่า subnet ชนกัน โดยปกติจะรู้ตอน apply ไปแล้วครึ่งทาง

ทดสอบว่า**ค่าที่ผิดต้องถูกปฏิเสธ** ก็ได้

```hcl
run "rejects_small_cidr" {
  command = plan
  variables { cidr = "10.20.0.0/24" }
  expect_failures = [var.cidr]
}
```

### เขียน test อะไรดี

อย่าทวนโค้ด ("ตั้ง port เป็น 80 แล้ว port ต้องเป็น 80") ให้เขียน**กฎที่ห้ามพังไม่ว่าใครจะแก้อะไร**

- private subnet ต้องไม่มีทางออกอินเทอร์เน็ต
- แอปรับจาก load balancer เท่านั้น
- disk ต้องเข้ารหัส และบังคับ IMDSv2
- ค่าผิดต้องถูกปฏิเสธ

### ติดตรงไหนบ่อย

| ข้อความ | แก้ |
|---|---|
| `unknown provider` | ยังไม่ได้ `terraform init` ในโฟลเดอร์ module |
| `Unknown condition value` | ค่านั้นยังไม่รู้ตอน plan เปลี่ยนเป็น `command = apply` ใช้กับ mock จึงไม่สร้างอะไรจริง |
| `... is an invalid ARN` | ค่าที่แต่งขึ้นไม่ผ่านการตรวจของ provider กำหนดเองด้วย `mock_resource` |

ข้อสุดท้ายเราเจอตอนรัน test เดียวกันด้วย OpenTofu ซึ่งแต่งค่าตั้งแต่ plan ส่วน Terraform แต่งตอน apply เครื่องมือสองตัวนี้เหมือนกันเกือบหมด แต่ไม่ทั้งหมด

**test แบบ mock ไม่ได้พิสูจน์ว่า AWS ยอมรับ** มันพิสูจน์แค่ว่าโค้ดเราคิดถูก อยากทดสอบของจริง ให้เขียน test ที่ไม่มี mock แล้วรันในบัญชีทดสอบ Terraform จะสร้าง ตรวจ แล้วลบให้ ช้าและเสียเงิน จึงทำเฉพาะ module สำคัญ

## 3. tflint และ checkov

**TFLint** ตรวจนิสัย ตอนเขียนบทนี้มันเจอว่าโจทย์ซ่อมของเราเองลืมระบุเวอร์ชัน

```console
$ docker run --rm -v "$PWD:/data" ghcr.io/terraform-linters/tflint --recursive
Warning: terraform "required_version" attribute is required (terraform_required_version)
  on terraform/drills/1/broken.tf line 1:
```

**Checkov** ตรวจความปลอดภัย รันครั้งแรกกับ module ของเรา

```console
$ checkov -d modules --framework terraform --compact --quiet
Passed checks: 53, Failed checks: 19, Skipped checks: 0

Check: CKV_AWS_131: "Ensure that ALB drops HTTP headers"
	FAILED for resource: aws_lb.main
Check: CKV2_AWS_12: "Ensure the default security group of every VPC restricts all traffic"
	FAILED for resource: aws_vpc.main
Check: CKV_AWS_260: "Ensure no security groups allow ingress from 0.0.0.0:0 to port 80"
	FAILED for resource: aws_vpc_security_group_ingress_rule.app_from_lb
...
```

19 ข้อ แต่ละข้อจบได้สามแบบ

| ตัดสิน | ตัวอย่าง | ทำอะไร |
|---|---|---|
| **ใช่ แก้** | header แปลก ๆ, security group `default`, กฎไม่มีคำอธิบาย | แก้ใน module |
| **รู้แล้ว ตั้งใจ** | ยังไม่มี HTTPS เพราะไม่มีโดเมน, WAF มีค่าใช้จ่าย | ข้าม**พร้อมเหตุผล** |
| **แจ้งผิด** | `CKV_AWS_260` กฎนี้รับจาก security group ไม่ใช่ `0.0.0.0/0` | ข้ามพร้อมเหตุผล |

เหตุผลเขียนไว้ใน [`.checkov.yml`](../../labs/terraform/.checkov.yml) รันอีกครั้งได้ 0 ข้อ จากนี้ข้อใหม่ที่โผล่คือของใหม่จริง ๆ

```bash
checkov --config-file .checkov.yml --skip-download
```

เครื่องมือที่แดงตลอดเวลาไม่มีใครอ่าน เปิดเป็น "ห้าม merge" ได้ก็ต่อเมื่อเคลียร์ให้เหลือศูนย์ก่อน

## 4. Pipeline

```mermaid
sequenceDiagram
  participant Dev as คนแก้
  participant PR as Pull request
  participant CI as GitHub Actions
  participant AWS
  Dev->>PR: เปิด PR
  PR->>CI: fmt, validate, test, scan
  CI->>AWS: plan ด้วย role อ่านอย่างเดียว
  CI-->>PR: แสดง plan
  Note over PR: คนอ่านโค้ด และ plan
  PR->>CI: merge เข้า main
  CI->>CI: รอคนอนุมัติ (environment)
  CI->>AWS: plan อีกครั้ง → ตรวจ → apply
```

ไฟล์ตัวอย่างสำหรับ AWS จริงอยู่ใน [`labs/terraform/ci/terraform.yml`](../../labs/terraform/ci/terraform.yml) จุดที่ต้องเข้าใจมีหกข้อ

**1. ไม่มี key ถาวร** GitHub แลก token เป็นสิทธิ์ชั่วคราวผ่าน OIDC ([ตอน 6.2](../aws/2-iam.md))

```yaml
permissions:
  contents: read
  id-token: write
```

**2. สอง role**

| role | ใครใช้ได้ | สิทธิ์ |
|---|---|---|
| plan | pull request ของ repo นี้ | อ่านทรัพยากร, อ่าน state, เขียนและลบไฟล์ `.tflock` |
| apply | งานที่ผ่าน environment `production` เท่านั้น | สร้างและแก้ |

trust policy ของ role apply ต้องระบุ `repo:<owner>/<repo>:environment:production` ถ้าเขียนแค่ `repo:<owner>/<repo>:*` PR ไหนก็ใช้ role นี้ได้

**3. plan ไม่ได้ปลอดภัยอย่างที่คิด** plan ของ PR คือการรันโค้ดจาก PR นั้น คนร้ายใส่ data source ชนิด `external` หรือ provider ของตัวเองเพื่อรันคำสั่งในเครื่อง CI แล้วเอาสิทธิ์ของ role plan ไปอ่าน state ซึ่งมีความลับ เราจึงไม่ plan ให้ PR จาก fork

```yaml
if: github.event.pull_request.head.repo.full_name == github.repository
```

**4. ทีละงาน และไม่ยกเลิกกลางคัน**

```yaml
concurrency:
  group: terraform-prod
  cancel-in-progress: false
```

ค่า `true` ที่ใช้กับ test ทั่วไปอันตรายมากที่นี่ มันฆ่า apply กลางทาง

**5. plan อยู่บนหน้า run ไม่ใช่ใน artifact** ไฟล์ plan มีความลับเป็นข้อความธรรมดา artifact ของ repo สาธารณะใครก็ดาวน์โหลดได้ `terraform show` ซ่อนค่า `sensitive` ให้ แต่ชื่อและโครงสร้างยังเห็นหมด repo ที่เก็บ infrastructure จริงจึงควรเป็น private

**6. ก่อน apply วางแผนใหม่แล้วให้เครื่องช่วยอ่าน** ของจริงอาจเปลี่ยนไปตั้งแต่ตอน review [`guard.py`](../../labs/terraform/ci/guard.py) อ่าน plan แบบ JSON และหยุดถ้ามีการลบ

```console
$ terraform show -json tfplan | ci/guard.py
ต้องเพิ่มใน allow-delete.txt ก่อน ถ้าตั้งใจ:
  ลบ: aws_vpc.old
  สร้างใหม่แทนของเดิม: module.web.aws_lb.main
```

ถ้าตั้งใจลบ ต้องเพิ่มชื่อลงใน `allow-delete.txt` **ใน PR เดียวกัน** คน review จึงเห็นคำว่า "ลบ" ใน diff ไม่ใช่ซ่อนอยู่ในบรรทัดที่ 340 ของ plan

## 5. apply ล้มใน CI

ไม่มี rollback อัตโนมัติ และ `git revert` ไม่ใช่ปุ่มย้อนเวลา มันแค่สร้างสภาพที่ต้องการใหม่ database ที่ถูกลบไปแล้วไม่กลับมาพร้อมข้อมูล

1. อ่าน error ว่าล้มที่ชิ้นไหน ก่อนหน้านั้นทำอะไรไปแล้ว
2. ดูว่า lock ค้างไหม
3. แก้แล้วเดินหน้าด้วย PR ใหม่ หรือ revert แล้ว**อ่าน plan ของ revert** เหมือน PR ปกติ

## 6. ใครรัน apply

| แบบ | เหมาะกับ |
|---|---|
| คนรันจากเครื่องตัวเอง | คนเดียว หรือเริ่มต้น |
| CI หลัง merge (บทนี้) | ทีมเล็กถึงกลาง |
| บริการเฉพาะ เช่น HCP Terraform, Spacelift หรือ Atlantis ที่ติดตั้งเอง | หลายทีม หลายสิบ state |

เมื่อ CI เป็นคนทำ ให้เอาสิทธิ์เขียนออกจากคน เหลือไว้เป็นช่องทางฉุกเฉินที่มีการบันทึก

## 7. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- ✅ [`iac-lab.yml`](../../.github/workflows/iac-lab.yml) รันจริงบน GitHub Actions ทุกครั้งที่ lab เปลี่ยน มีทั้ง fmt, validate, test, TFLint, Checkov และสร้างระบบบน AWS จำลอง รวมถึง test module ด้วย OpenTofu
- ✅ `guard.py` หยุดการลบและปล่อยการสร้างใหม่ ตรวจใน CI กับ plan จริง
- ❌ `ci/terraform.yml` ตรวจแค่ไวยากรณ์ด้วย actionlint ยังไม่ได้รันกับ role และบัญชีจริง

## แบบฝึก

1. รัน `./test.sh static` และ `./test.sh modules`
2. เขียน test ว่า `web` ต้องมี `deregistration_delay` ไม่เกิน 60 วินาที
3. เขียน test ว่า `dev` กับ `prod` ใช้ช่วง IP ไม่ซ้ำกัน ใส่ไว้ที่ไหนดี
4. ใช้ `guard.py` กับ plan ที่เปลี่ยนชื่อ bucket ใน `examples/first`
5. **ทำให้พัง:** ปิด `encrypted` ใน launch template แล้วดูว่า test กับ Checkov ตัวไหนจับได้
6. **โจทย์ซ่อม:** เพื่อนตั้ง trust policy ของ role apply เป็น `repo:acme/infra:*` อธิบายเป็นขั้นตอนว่าคนที่เปิด PR ได้จะทำอะไรได้บ้าง

<details><summary>แนวตอบข้อ 3, 5 และ 6</summary>

ข้อ 3: ไม่ใช่ใน module เพราะ module เห็นทีละชุด ให้ย้ายตาราง CIDR ไปไว้ไฟล์กลาง หรือเขียน script ใน CI ที่ดึง `cidr` จากทุกโฟลเดอร์ใน `live/` มาเทียบ

ข้อ 5: test จับได้ แต่ Checkov ขึ้น `Failed checks: 0` เครื่องมือสำเร็จรูปไม่ครอบคลุมทุกช่อง กฎที่สำคัญกับเราต้องเขียน test เอง

ข้อ 6: เปิด PR ที่แก้ workflow ให้ขอ role apply → OIDC token ของ PR ตรงกับ `*` → ได้สิทธิ์เขียน prod โดยไม่มีใคร review หรืออนุมัติ
</details>

## เช็กความเข้าใจ

1. `validate` ผ่าน แต่ apply ล้ม เป็นไปได้ไหม ยกตัวอย่าง
2. test แบบ mock พิสูจน์อะไรไม่ได้
3. ทำไมไม่ plan ให้ PR จาก fork
4. ทำไม `cancel-in-progress: true` อันตรายกับ apply
5. Checkov แจ้ง 200 ข้อใน repo เก่า เริ่มอย่างไร

<details><summary>เฉลย</summary>

1. ได้ เช่น subnet ซ้อนกัน ชื่อซ้ำ quota เต็ม หรือไม่มีสิทธิ์ `validate` ไม่รู้จัก AWS
2. AWS ยอมรับคำสั่งไหม และระบบทำงานจริงไหม
3. plan รันโค้ดจาก PR และ role ของมันอ่าน state ที่มีความลับได้
4. ฆ่ากลางทาง ของสร้างค้างครึ่งหนึ่งและ lock ค้าง
5. จดของเดิมไว้เป็น baseline ห้ามเพิ่มของใหม่ แล้วทยอยแก้ตามความร้ายแรง
</details>

## อ่านต่อ

- [Tests](https://developer.hashicorp.com/terraform/language/tests) และ [Mocking](https://developer.hashicorp.com/terraform/language/tests/mocking)
- [Running Terraform in automation](https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform)
- [GitHub: OIDC ใน AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws)

[← 7.6](6-aws-system.md) · [ถัดไป: 7.8 ไล่ปัญหา →](8-debug.md)
