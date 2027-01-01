# 7.9 CloudFormation: อ่านออก เขียนได้ และรู้ว่าเมื่อไรควรใช้

**จบตอนนี้ทำได้:** อ่าน template ที่เจอในบริษัท, แก้ผ่าน change set และตอบได้ว่าต่างจาก Terraform อย่างไร

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [7.6](6-aws-system.md)

## 1. ทำไมต้องรู้ทั้งที่ใช้ Terraform

- หลายบริษัทที่ใช้ AWS อย่างเดียวเลือกตัวนี้ และอยู่ในข้อสอบ SOA-C03 กับ SAA-C03
- AWS CDK, SAM และ Elastic Beanstalk สร้าง CloudFormation ข้างใต้ เวลาพังต้องอ่านมัน
- ผู้ขายหลายรายให้ติดตั้งด้วยปุ่ม "Launch Stack" ซึ่งคือ template หนึ่งไฟล์

## 2. คำที่ใช้

| CloudFormation | Terraform |
|---|---|
| template (YAML/JSON) | ไฟล์ `.tf` |
| **stack** ของหนึ่งชุดจาก template | state หนึ่งชุด |
| Parameters | variable |
| Resources | resource |
| Outputs | output |
| **change set** | plan |
| `!Ref`, `!GetAtt` | `aws_vpc.main.id` |
| nested stack | module |

ความต่างที่ใหญ่ที่สุดคือ **AWS เป็นคนเก็บ state และเป็นคนรัน** ไม่มีไฟล์ state ให้หาย ไม่มี lock ให้ค้าง ปิดโน้ตบุ๊กกลางทางก็ทำต่อจนจบ

## 3. อ่าน template

[`labs/cloudformation/network.yaml`](../../labs/cloudformation/network.yaml) ตัดมาบางส่วน

```yaml
Parameters:
  Environment:
    Type: String
    Default: dev
    AllowedValues: [dev, prod]
  WebCidr:
    Type: String

Mappings:
  Network:
    dev: { Cidr: 10.81.0.0/16, A: 10.81.1.0/24, B: 10.81.2.0/24 }
    prod: { Cidr: 10.82.0.0/16, A: 10.82.1.0/24, B: 10.82.2.0/24 }

Resources:
  Vpc:
    Type: AWS::EC2::VPC
    Properties:
      CidrBlock: !FindInMap [Network, !Ref Environment, Cidr]

  WebSecurityGroup:
    Type: AWS::EC2::SecurityGroup
    Properties:
      GroupDescription: web
      VpcId: !Ref Vpc
      SecurityGroupIngress:
        - { IpProtocol: tcp, FromPort: 80, ToPort: 80, CidrIp: !Ref WebCidr }

Outputs:
  VpcId:
    Value: !Ref Vpc
    Export:
      Name: !Sub "cfn-${Environment}-vpc"
```

| ฟังก์ชัน | ได้ |
|---|---|
| `!Ref Vpc` | ID ของทรัพยากร หรือค่าของ parameter |
| `!GetAtt Lb.DNSName` | ช่องอื่นของทรัพยากร |
| `!Sub "web-${Environment}"` | ใส่ค่าลงในข้อความ |
| `!FindInMap [ตาราง, แถว, ช่อง]` | ค้นจาก `Mappings` |
| `!If [เงื่อนไข, a, b]` | เลือกจาก `Conditions` |
| `!ImportValue ชื่อ` | ค่าที่ stack อื่น Export ไว้ |

`!Ref` คืนอะไรขึ้นกับชนิด ส่วนใหญ่เป็น ID หรือชื่อ ต้องเปิดดูหัวข้อ *Return values* ของทรัพยากรนั้น ลำดับการสร้างมาจาก `!Ref` เหมือน Terraform และมี `DependsOn` ให้เมื่อจำเป็น

## 4. ตรวจก่อนส่ง

```console
$ cfn-lint network.yaml
E3058 One of ['CidrBlock', 'Ipv4IpamPoolId', …] is a required property
network.yaml:30:5

E1020 'Vpcc' is not one of ['Environment', 'WebCidr', 'Vpc', 'SubnetA', …]
network.yaml:31:7

E3002 Additional properties are not allowed ('CidrBlok' was unexpected. Did you mean 'CidrBlock'?)
network.yaml:32:7
```

ติดตั้งด้วย `pip install cfn-lint` คุ้มมาก เพราะถ้าไม่มี จะรู้เมื่อ AWS สร้างไปแล้วครึ่งทางและย้อนกลับให้

## 5. สร้าง แก้ ลบ

```console
$ aws cloudformation deploy --stack-name cfn-dev --template-file network.yaml \
    --parameter-overrides Environment=dev WebCidr=203.0.113.7/32
Waiting for changeset to be created..
Waiting for stack create/update to complete
Successfully created/updated stack - cfn-dev
```

```console
$ aws cloudformation list-stack-resources --stack-name cfn-dev \
    --query 'StackResourceSummaries[].[LogicalResourceId,PhysicalResourceId,ResourceStatus]' --output table
|  Vpc             |  vpc-e1bff1110bc6643b6     |  CREATE_COMPLETE  |
|  SubnetA         |  subnet-0a4490e22beb6d27a  |  CREATE_COMPLETE  |
|  SubnetB         |  subnet-900d34429c60e1f52  |  CREATE_COMPLETE  |
|  WebSecurityGroup|  sg-61345a4fe9d0dac46      |  CREATE_COMPLETE  |
```

ตารางนี้คือสิ่งที่ Terraform เก็บใน state

`deploy` ทำ change set แล้วรันต่อทันทีโดยไม่ให้ดู ใน prod ให้แยกสองจังหวะ

```bash
aws cloudformation deploy ... --no-execute-changeset
aws cloudformation describe-change-set --change-set-name <arn ที่ได้> \
  --query 'Changes[].ResourceChange.[Action,LogicalResourceId,Replacement]' --output table
aws cloudformation execute-change-set --change-set-name <arn ที่ได้>
```

ช่อง **`Replacement: True`** คือ `-/+` ของ Terraform ให้หยุดดูเหมือนกัน ส่วน `Conditional` แปลว่ายังบอกไม่ได้

ไม่มีอะไรเปลี่ยนจะได้ error ไม่ใช่ความสำเร็จเงียบ ๆ

```console
An error occurred (ValidationError) ... No updates are to be performed.
```

ใน CI ใส่ `--no-fail-on-empty-changeset`

## 6. ล้มแล้วย้อนกลับให้เอง

จุดที่ต่างจาก Terraform ชัดที่สุด ชิ้นไหนล้ม CloudFormation ย้อนทุกชิ้นกลับให้

| สถานะ | แปลว่า | ไปต่อ |
|---|---|---|
| `CREATE_COMPLETE`, `UPDATE_COMPLETE` | สำเร็จ | |
| `ROLLBACK_COMPLETE` | สร้างครั้งแรกล้ม ย้อนแล้ว | **แก้ต่อไม่ได้** ต้องลบ stack แล้วสร้างใหม่ |
| `UPDATE_ROLLBACK_COMPLETE` | แก้ไม่สำเร็จ กลับไปของเดิมแล้ว | แก้ template แล้วลองใหม่ |
| `UPDATE_ROLLBACK_FAILED` | ย้อนก็ไม่สำเร็จ | แก้ต้นเหตุ แล้ว `continue-update-rollback` |
| `DELETE_FAILED` | มีชิ้นที่ลบไม่ได้ เช่น bucket มีของ | จัดการชิ้นนั้นแล้วลบใหม่ |

หาสาเหตุจาก **event แรกที่ล้ม** ที่เหลือคือผลที่ตามมา

```bash
aws cloudformation describe-stack-events --stack-name cfn-dev \
  --query 'reverse(StackEvents)[?contains(ResourceStatus, `FAILED`)].[LogicalResourceId,ResourceStatusReason]' \
  --output text | head -3
```

เจอข้อความ `Resource creation cancelled` ให้ข้าม มันถูกยกเลิกเพราะชิ้นอื่นล้มก่อน

## 7. กันข้อมูลหาย

```yaml
  Database:
    Type: AWS::RDS::DBInstance
    DeletionPolicy: Snapshot          # ลบ stack → เก็บ snapshot
    UpdateReplacePolicy: Snapshot     # ถูกแทนที่ → เก็บ snapshot
```

ต้องใส่**ทั้งสองบรรทัด** คนมักลืมอันที่สอง ซึ่งเป็นกรณีที่เกิดโดยไม่ตั้งใจมากกว่า ค่าอื่นคือ `Retain` (ไม่ลบเลย) และ `Delete`

เปิดกันลบทั้ง stack เพิ่มด้วย

```bash
aws cloudformation update-termination-protection --stack-name cfn-prod --enable-termination-protection
```

`Export` ก็เป็นตัวล็อกชนิดหนึ่ง ตราบใดที่มี stack อื่น `!ImportValue` อยู่ จะแก้หรือลบค่านั้นไม่ได้ ปลอดภัย แต่ทำให้แก้ network ยากขึ้นมาก

## 8. Drift

CloudFormation **ไม่ดูของจริงตอน update** มันเทียบ template ใหม่กับ template เก่า ถ้ามีคนแก้ด้วยมือ มันไม่รู้และไม่แก้กลับ ต้องสั่งตรวจเอง

```bash
aws cloudformation detect-stack-drift --stack-name cfn-dev
aws cloudformation describe-stack-resource-drifts --stack-name cfn-dev \
  --stack-resource-drift-status-filters MODIFIED DELETED
```

## 9. เลือกอย่างไร

| | CloudFormation | Terraform / OpenTofu |
|---|---|---|
| ใช้กับ | AWS เป็นหลัก | AWS, GitHub, Cloudflare, Datadog และอื่น ๆ |
| state | AWS ดูแล | เราดูแล |
| ล้ม | ย้อนให้ | หยุดค้าง เดินหน้าต่อเอง |
| เห็น drift | ต้องสั่งตรวจ | ทุกครั้งที่ plan เฉพาะของที่โค้ดพูดถึง |
| วนซ้ำ | `Fn::ForEach` แบบจำกัด | `for_each` |
| ภาษา | YAML ยาว | HCL |
| หลายบัญชี | StackSets ในตัว | ทำเอง |

ใช้ตามที่ทีมใช้อยู่ ถ้าเริ่มใหม่และมีแต่ AWS ทั้งคู่ใช้ได้ดี สิ่งที่ไม่ควรคือ**ให้สองตัวดูแลของชิ้นเดียวกัน**

**CDK** คือการเขียน TypeScript หรือ Python แล้วแปลงเป็น CloudFormation เหมาะกับทีมนักพัฒนา เวลาพังต้องกลับมาอ่านสิ่งที่เรียนในตอนนี้

## 10. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- ✅ cfn-lint, สร้าง, แก้ parameter และลบ รันจริงกับ AWS จำลอง และอยู่ใน CI ([`test.sh`](../../labs/cloudformation/test.sh))
- ❌ การย้อนกลับ, รายละเอียดใน change set, `DeletionPolicy` และ drift detection มาจากเอกสาร ตัวจำลองไม่คืนรายละเอียดของ change set และตอบ 500 เมื่อสั่งตรวจ drift

## แบบฝึก

```bash
cd labs/terraform && ./emulator.sh start && source env.sh && cd ../cloudformation
pip install cfn-lint
```

1. สร้าง stack `cfn-dev` แล้วสร้าง `cfn-prod` จาก template เดียวกัน
2. เพิ่ม private subnet สองอัน ผ่าน `cfn-lint` ก่อนส่ง
3. แปลง `aws_lb_target_group` ของตอน 7.6 เป็น YAML
4. **ทำให้พัง:** พิมพ์ `!Ref Vpcc` และ `CidrBlok` แล้วแก้ตามที่ `cfn-lint` บอก จากนั้นลองส่งทั้งที่ผิดไปที่ AWS จำลอง ข้อความที่ได้ช่วยอะไรไหม
5. **โจทย์ซ่อม:** stack ใหม่ค้างที่ `ROLLBACK_COMPLETE` เพื่อน `deploy` ซ้ำสามรอบก็ไม่ผ่าน อธิบายและแก้

<details><summary>แนวตอบข้อ 5</summary>

`ROLLBACK_COMPLETE` เกิดจากการสร้างครั้งแรกล้ม stack นี้ update ไม่ได้อีก ดู event ที่ล้มก่อนเพื่อรู้สาเหตุ แล้ว `delete-stack` (ข้างในไม่มีของเหลือแล้ว) แก้ template และสร้างใหม่
</details>

## เช็กความเข้าใจ

1. state ของ CloudFormation อยู่ที่ไหน
2. `Replacement: True` เทียบกับอะไรใน Terraform
3. ใส่ `DeletionPolicy: Retain` แล้วข้อมูลยังหายได้ไหม
4. มีคนแก้ security group ด้วยมือ แล้วเรา update stack โดยไม่ได้แตะส่วนนั้น เกิดอะไรขึ้น

<details><summary>เฉลย</summary>

1. ใน AWS ผูกกับ stack เราไม่ต้องเก็บ
2. `-/+`
3. ได้ ถ้าทรัพยากรถูก**แทนที่** ต้องมี `UpdateReplacePolicy` ด้วย
4. ไม่เกิดอะไร การแก้ด้วยมือยังอยู่ เพราะมันเทียบ template ไม่ได้เทียบของจริง
</details>

## อ่านต่อ

- [CloudFormation best practices](https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/best-practices.html)
- [Stack status codes](https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/view-stack-events.html)
- [UpdateReplacePolicy](https://docs.aws.amazon.com/AWSCloudFormation/latest/TemplateReference/aws-attribute-updatereplacepolicy.html)

[← 7.8](8-debug.md) · [ถัดไป: 7.10 Ansible →](10-ansible.md)
