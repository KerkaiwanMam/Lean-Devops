# 7.6 ทั้งระบบของบท 6 เป็นโค้ด

**จบตอนนี้ทำได้:** สร้างและลบระบบหลายเครื่องหลัง load balancer ด้วยคำสั่งเดียว และอธิบายโค้ดทุกก้อนได้

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [7.5](5-modules.md), [6.3 VPC](../aws/3-vpc.md), [6.9 Load balancing](../aws/9-load-balancing.md) และ [6.10 Auto Scaling](../aws/10-auto-scaling.md)

## 1. ภาพรวม

```mermaid
flowchart TB
  U[ผู้ใช้จาก allowed_cidrs] -->|80| LB
  subgraph VPC [VPC 10.30.0.0/16]
    subgraph A [AZ a]
      PA[public 10.30.1.0/24]
      QA[private 10.30.11.0/24]
    end
    subgraph B [AZ b]
      PB[public 10.30.2.0/24]
      QB[private 10.30.12.0/24]
    end
    LB[load balancer] -->|80 เท่านั้น| ASG[Auto Scaling group<br/>2–4 เครื่อง]
  end
  ASG -.อยู่ใน.- PA
  ASG -.อยู่ใน.- PB
```

ระบบเดียวกับ [`labs/aws/ha/up.sh`](../../labs/aws/ha/up.sh) ทุกชิ้น ต่างที่แก้ได้ ลบได้ และทำอีกชุดได้

```bash
aws s3 mb s3://lean-devops-tfstate      # ครั้งเดียว ถ้ายังไม่มีจากตอน 7.3
cd labs/terraform/live/prod
terraform init
terraform apply
```

```console
Plan: 30 to add, 0 to change, 0 to destroy.
...
module.web.aws_lb.main: Creation complete after 1m0s
Apply complete! Resources: 30 added, 0 changed, 0 destroyed.

Outputs:
url = "http://lean-devops-prod-1.ap-southeast-1.elb.amazonaws.com"
```

## 2. Network

[`modules/network/main.tf`](../../labs/terraform/modules/network/main.tf)

```hcl
locals {
  zones = slice(data.aws_availability_zones.available.names, 0, var.zone_count)
}

resource "aws_subnet" "public" {
  for_each = { for index, zone in local.zones : zone => index + 1 }

  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.cidr, 8, each.value)
  availability_zone       = each.key
  map_public_ip_on_launch = true
}
```

อ่าน `for_each` จากขวา: เอารายชื่อ AZ มาทำ map ที่ key เป็นชื่อ AZ และ value เป็นเลข 1, 2 ได้ `{ "ap-southeast-1a" = 1, "ap-southeast-1b" = 2 }` แล้ว `cidrsubnet` เปลี่ยนเลขเป็น `10.30.1.0/24`, `10.30.2.0/24` ส่วน private เริ่มที่ 11 จึงไม่ชนกัน

ใช้ชื่อ AZ เป็น key ไม่ใช่เลขลำดับ เพื่อให้เพิ่ม AZ ที่สามแล้วสองอันเดิมไม่ขยับ

```hcl
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id
}
```

ก้อนนี้ดูว่างเปล่าแต่ทำงานจริง AWS แถม security group ชื่อ `default` ที่เปิดให้กันเองมากับทุก VPC เขียนโดยไม่ใส่กฎแปลว่า "ไม่ต้องมีกฎเลย" Terraform จะเอากฎที่แถมมาออก

private subnet มี route table ที่ไม่มีทางออก และ lab นี้ไม่มี NAT gateway เพราะคิดเงินรายชั่วโมง เครื่องแอปจึงอยู่ public subnet แต่ security group กันไว้ ระบบจริงที่มีงบให้ย้ายแอปไป private แล้วเพิ่ม NAT หรือ VPC endpoint

## 3. Security group: ใครคุยกับใครได้

[`modules/web/security.tf`](../../labs/terraform/modules/web/security.tf)

```hcl
resource "aws_vpc_security_group_ingress_rule" "app_from_lb" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.lb.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}
```

แอปรับจาก **security group ของ load balancer** ไม่ใช่จากช่วง IP ต่อให้เครื่องมี public IP ก็ไม่มีใครเรียกตรงได้

ทำไมแยกกฎเป็น resource ต่างหาก แทนที่จะเขียน `ingress { }` ไว้ใน `aws_security_group` เพราะ `lb` อ้างถึง `app` และ `app` อ้างถึง `lb` ถ้าเขียนรวมจะวนกัน

```console
Error: Cycle:
  aws_security_group.lb
  aws_security_group.app
```

แยกแล้วสร้าง group เปล่าทั้งสองอันก่อน แล้วค่อยใส่กฎ ห้ามใช้ทั้งสองแบบกับ group เดียวกัน มันจะลบกฎของกันและกันไปมาทุกครั้งที่ apply

ท้ายไฟล์มี `aws_vpc_security_group_rules_exclusive` จาก[ตอน 7.4](4-change.md) กันคนเปิด port เพิ่มด้วยมือ

## 4. Launch template: เครื่องหน้าตาอย่างไร

[`modules/web/main.tf`](../../labs/terraform/modules/web/main.tf)

```hcl
resource "aws_launch_template" "app" {
  image_id  = data.aws_ssm_parameter.ami.insecure_value
  user_data = base64encode(var.user_data)

  metadata_options {
    http_tokens                 = "required"   # IMDSv2
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_type = "gp3"
      encrypted   = true
    }
  }
}
```

- **AMI** ถามจาก SSM parameter ที่ AWS ดูแล ได้ตัวล่าสุดเสมอ ช่องชื่อ `insecure_value` ฟังดูน่ากลัว แต่แปลว่า "ค่านี้ไม่ลับ จึงแสดงใน plan ได้" ถ้าใช้ `value` ตัว AMI จะขึ้นเป็น `(sensitive value)` อ่าน plan ไม่ออก
- **`http_tokens = "required"`** กันช่องโหว่ที่หลอกให้แอปไปอ่าน credential ของเครื่อง ([ตอน 6.4](../aws/4-ec2.md))
- **`hop_limit = 1`** container ในเครื่องเรียก metadata ไม่ถึง

## 5. Auto Scaling group: ปล่อยเวอร์ชันใหม่ได้ในตัว

```hcl
resource "aws_autoscaling_group" "app" {
  min_size          = var.size.min
  max_size          = var.size.max
  health_check_type = "ELB"

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version   # ← สำคัญ
  }

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 100
      max_healthy_percentage = 200
    }
  }
}
```

ตั้งใจไม่ใส่ `desired_capacity` เพราะ scaling policy เป็นคนปรับ ถ้าใส่ไว้ ทุก apply จะดึงจำนวนเครื่องกลับ ตอนคนเยอะที่ระบบขยายเป็น 4 เครื่อง ใคร apply แก้ tag จะหดเหลือ 2

`version = ...latest_version` ไม่ใช่ `"$Latest"` ต่างกันตรงที่ `"$Latest"` เป็นข้อความคงที่ plan จึงไม่เห็นความเปลี่ยนแปลง และ `instance_refresh` ไม่เริ่ม

ปล่อยเวอร์ชันใหม่

```bash
terraform apply -var=release=v2
```

user data เปลี่ยน → launch template เวอร์ชันใหม่ → group เห็นเลขใหม่ → เปลี่ยนเครื่องโดยเปิดตัวใหม่ให้พร้อมก่อน apply จบเมื่อ**เริ่ม**เปลี่ยน ไม่ได้รอจนเปลี่ยนครบ ต้องดูต่อเอง

```bash
aws autoscaling describe-instance-refreshes --auto-scaling-group-name lean-devops-prod \
  --query 'InstanceRefreshes[0].[Status,PercentageComplete,StatusReason]'
```

## 6. สิ่งที่โค้ดไม่ได้บอก

Terraform บอกว่า `Apply complete!` แปลว่า AWS รับคำสั่งครบ **ไม่ได้แปลว่าเว็บเปิดได้** เครื่องอาจยังติดตั้ง Docker อยู่ หรือแอปอาจ crash ปิดงานด้วยการตรวจจริง

```bash
curl --fail --retry 30 --retry-delay 10 --retry-all-errors "$(terraform output -raw url)/version"
```

## 7. เทียบกับ script เดิม

| | `labs/aws` (bash) | `labs/terraform` |
|---|---|---|
| ความยาว | 245 บรรทัด | ราว 480 บรรทัด รวม variable และคำอธิบาย |
| รันซ้ำ | หยุดและบอกว่ามีแล้ว | ไม่เปลี่ยนอะไร |
| แก้ขนาดเครื่อง | ไม่มีทาง ต้องเขียนเพิ่ม | แก้หนึ่งบรรทัด |
| สร้างชุดที่สอง | ชื่อชนกัน | โฟลเดอร์ใหม่ |
| ลบ | `down.sh` ที่เขียนลำดับเอง | `destroy` |
| ต้องเก็บ state | ไม่ต้อง | ต้อง |

Terraform ไม่ได้สั้นกว่า มันคุ้มเมื่อระบบต้อง**เปลี่ยน**

## 8. ก่อนใช้กับ AWS จริง

- เปลี่ยนชื่อ bucket ของ state เพราะชื่อซ้ำกันทั้งโลกไม่ได้
- **อย่า** `source env.sh` ให้ใช้ `aws sso login` แทน
- `allowed_cidrs` ใส่ IP ของตัวเอง `curl -s https://checkip.amazonaws.com`
- load balancer และเครื่องคิดเงินทันที ตั้งงบไว้ตาม[ตอน 6.1](../aws/1-fundamentals.md) และ `terraform destroy` ทุกครั้งที่เลิกเรียน
- ก่อนเปิดให้คนทั่วไปต้องมีโดเมนและ HTTPS ([6.9](../aws/9-load-balancing.md), [6.11](../aws/11-dns-cdn.md))

## 9. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- ✅ สร้าง 30 ชิ้นและลบครบ ทั้ง dev และ prod บน AWS จำลอง เครื่อง 2 ตัวลงทะเบียนกับ load balancer
- ✅ user data ตัวเดียวกันนี้ทดสอบบน Amazon Linux 2023 จริงใน CI ของบท 6
- ⚠️ หลัง apply บนตัวจำลอง `plan` ยังขึ้นการเปลี่ยนแปลง 5 รายการ เพราะ moto ไม่จำค่าบางช่อง ของจริงควรว่าง **ถ้าบน AWS จริงไม่ว่าง ให้ถือว่าเป็นปัญหาแล้วหาสาเหตุ**
- ❌ ยังไม่ได้รันกับบัญชี AWS จริง รวมถึงการปล่อย v2 ผ่าน instance refresh ซึ่งตัวจำลองทำไม่ได้

## แบบฝึก

1. สร้าง prod แล้วใช้ `terraform state list` จับคู่แต่ละชิ้นกับภาพในข้อ 1
2. เพิ่ม AZ ที่สามให้ prod ผ่าน `zone_count` **ก่อน apply ครั้งแรก** แล้วดูว่า plan เพิ่มกี่ชิ้น
3. เพิ่ม S3 bucket สำหรับไฟล์แนบ และสิทธิ์ให้ role ของแอปอ่านเขียนได้เฉพาะ bucket นั้น ([ตอน 6.6](../aws/6-s3.md))
4. อธิบายว่าถ้าเปลี่ยน `instance_type` จะเกิดอะไรกับผู้ใช้ เรียงทีละขั้น
5. **ทำให้พัง:** ใส่ `desired_capacity = 2` แล้วอธิบายว่าตอนคนเยอะจะเกิดอะไรเมื่อมีคน apply
6. **โจทย์ซ่อม:** ทำ[ข้อ 4](../../labs/terraform/drills/README.md) แก้ `Cycle`

<details><summary>แนวตอบข้อ 2 และ 4</summary>

ข้อ 2: เพิ่ม 4 ชิ้น คือ public subnet, private subnet และการผูก route table ของแต่ละอัน

ข้อ 4: launch template ได้เวอร์ชันใหม่ → group เริ่ม instance refresh → เปิดเครื่องใหม่จนผ่าน health check → ค่อยถอดเครื่องเก่า รอ request ค้าง 30 วินาทีตาม `deregistration_delay` → ปิด ผู้ใช้ไม่ควรเห็นอะไร
</details>

## เช็กความเข้าใจ

1. ทำไมแยกกฎ security group ออกจากตัว group
2. ทำไมไม่ใส่ `desired_capacity`
3. ใช้ `"$Latest"` แทน `latest_version` แล้วอะไรไม่ทำงาน
4. `Apply complete!` รับประกันอะไร และไม่รับประกันอะไร

<details><summary>เฉลย</summary>

1. สอง group อ้างถึงกัน เขียนรวมแล้วเกิด Cycle
2. Auto Scaling เป็นคนปรับ ใส่แล้ว apply จะดึงจำนวนกลับ
3. Terraform ไม่เห็นว่า group เปลี่ยน instance refresh จึงไม่เริ่ม เครื่องเก่ายังรันเวอร์ชันเดิม
4. AWS สร้างของครบตามคำสั่ง ไม่รับประกันว่าแอปตอบ
</details>

## อ่านต่อ

- [aws_autoscaling_group](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/autoscaling_group)
- [Instance refresh](https://docs.aws.amazon.com/autoscaling/ec2/userguide/asg-instance-refresh.html)

[← 7.5](5-modules.md) · [ถัดไป: 7.7 ทดสอบและ CI →](7-test-ci.md)
