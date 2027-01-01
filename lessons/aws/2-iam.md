# 6.2 IAM: ใครทำอะไรได้

**จบตอนนี้ทำได้:** อ่าน policy ได้ทุกบรรทัด เขียนสิทธิ์ที่แคบพอ หาสาเหตุของ `AccessDenied` และให้ GitHub Actions เข้า AWS โดยไม่มี key

IAM คือหัวข้อที่คุ้มเวลาที่สุดของ AWS เพราะทุกบริการใช้ร่วมกัน และตั้งผิดครั้งเดียวเสียหายได้ทั้งบัญชี

## ตัวละคร

| คำ | คือ | เหมือนกับ |
|---|---|---|
| **Root user** | เจ้าของบัญชี ทำได้ทุกอย่าง | เจ้าของตึก |
| **IAM user** | ตัวตนถาวร มีรหัสผ่านหรือ key | บัตรพนักงาน |
| **IAM group** | กลุ่ม user ไว้ให้สิทธิ์ทีเดียว | แผนก |
| **IAM role** | ตัวตนที่ **สวมชั่วคราว** ไม่มีรหัสของตัวเอง | เสื้อกั๊ก "ช่างไฟ" ใครได้รับอนุญาตก็สวมได้ ถอดแล้วหมดสิทธิ์ |
| **Policy** | เอกสารบอกว่าทำอะไรได้ | รายการห้องที่เข้าได้ |
| **Principal** | คนหรือโปรแกรมที่กำลังขอ | คนที่ยืนหน้าประตู |

**กฎเลือก:** คนใช้ Identity Center, โปรแกรมบน AWS ใช้ role, โปรแกรมนอก AWS ใช้ OIDC **access key ถาวรเป็นทางสุดท้าย**

## อ่าน policy

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ReadReports",
      "Effect": "Allow",
      "Action": ["s3:GetObject"],
      "Resource": "arn:aws:s3:::reports/*",
      "Condition": { "Bool": { "aws:SecureTransport": "true" } }
    }
  ]
}
```

| ส่วน | ถามว่า | ในตัวอย่าง |
|---|---|---|
| `Effect` | อนุญาตหรือห้าม | อนุญาต |
| `Action` | ทำอะไร | อ่านไฟล์ |
| `Resource` | กับอะไร | ทุกไฟล์ใน `reports` |
| `Condition` | เมื่อไร | เฉพาะผ่าน HTTPS |
| `Version` | เวอร์ชันของ **ภาษา** policy | ใช้ค่านี้เสมอ ไม่ใช่วันที่เขียน |

**กับดัก S3:** `s3:ListBucket` ทำกับ **bucket** (`arn:aws:s3:::reports`) ส่วน `s3:GetObject` ทำกับ **ไฟล์ข้างใน** (`arn:aws:s3:::reports/*`) ใส่ ARN ผิดแบบจะโดนปฏิเสธทั้งที่ action ถูก

## AWS ตัดสินอย่างไร

```mermaid
flowchart TD
  A[คำขอ] --> B{มี Deny ตรงไหม<br/>ใน policy ใดก็ตาม}
  B -- มี --> X[ปฏิเสธ]
  B -- ไม่มี --> C{เพดานอนุญาตไหม<br/>SCP, permissions boundary}
  C -- ไม่ --> X
  C -- ใช่ --> D{มี Allow ตรงไหม}
  D -- มี --> Y[อนุญาต]
  D -- ไม่มี --> X
```

จำสามข้อ

1. **เริ่มจากห้าม** ไม่เขียนอะไรเลย = ทำไม่ได้ (implicit deny)
2. **Allow หนึ่งที่ก็พอ** ภายในบัญชีเดียวกัน
3. **Deny ชนะเสมอ** ไม่ว่าจะมี Allow กี่ที่ (explicit deny)

ภาพนี้ย่อสำหรับกรณีทั่วไปในบัญชีเดียว การเข้าข้ามบัญชีต้องได้รับอนุญาตทั้งสองฝั่ง และ trust policy ของ role กับ key policy ของ KMS มีกฎพิเศษ ([Policy evaluation logic](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html))

### Policy มีหลายแบบ

| แบบ | ติดอยู่กับ | ให้สิทธิ์ได้ไหม |
|---|---|---|
| **Identity-based** | user, group, role | ได้ |
| **Resource-based** | ทรัพยากร เช่น bucket | ได้ |
| **Permissions boundary** | user, role | ไม่ได้ เป็นแค่เพดาน |
| **SCP** | ทั้งบัญชีใน Organizations | ไม่ได้ เป็นแค่เพดาน |

เพดานเหมือนวงเงินบัตร มีวงเงินไม่ได้แปลว่ามีเงิน

## Role ทำงานอย่างไร

Role มี policy สองใบ ห้ามสับสน

- **Trust policy** ใคร **สวม** role นี้ได้
- **Permissions policy** สวมแล้ว **ทำอะไร** ได้

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": { "Service": "ec2.amazonaws.com" },
      "Action": "sts:AssumeRole"
    }
  ]
}
```

ใบนี้บอกว่า EC2 สวมได้ เมื่อสวม AWS ให้ credential ที่ **หมดอายุเอง** และต่ออายุให้อัตโนมัติ โปรแกรมบนเครื่องใช้ได้เลยโดยไม่ต้องเก็บ key

สิ่งที่ผูกกับเครื่อง EC2 จริง ๆ คือ **instance profile** ซึ่งเป็นกล่องใส่ role console สร้างให้เงียบ ๆ แต่ CLI กับ Terraform ต้องสร้างเอง

> **`iam:PassRole`** คือสิทธิ์ "มอบ role ให้บริการอื่นใช้" ถ้าให้กว้าง คนที่สิทธิ์น้อยจะสร้าง EC2 พร้อม role ระดับ admin แล้วเข้าไปใช้สิทธิ์นั้นได้ จำกัด `Resource` ของสิทธิ์นี้เสมอ

## เขียนให้แคบพอ

1. เริ่มจากว่างหรือ managed policy ที่ใกล้ที่สุด
2. รันงานจริง แล้วดูว่าใช้อะไรบ้าง
3. ตัดส่วนเกินด้วย **IAM Access Analyzer** และช่อง last accessed ใน console
4. แทน `*` ด้วย ARN และเพิ่ม `Condition`

| เขียนแบบนี้ | ปัญหา |
|---|---|
| `"Action": "*", "Resource": "*"` | คือ admin |
| `"NotAction": "iam:*"` คู่กับ Allow | ให้ **ทุกอย่างที่เหลือ** รวมบริการที่ยังไม่เกิด |
| `"Principal": "*"` ใน bucket policy | ทุกคนในโลก |
| trust policy ของ OIDC ที่ไม่ตรวจ `sub` | repo ของคนอื่นสวม role เราได้ |

## แก้ `AccessDenied`

ข้อความบอกเกือบครบอยู่แล้ว อ่านให้จบก่อน

```text
User: arn:aws:sts::111122223333:assumed-role/app/i-0abc is not authorized to perform:
s3:GetObject on resource: arn:aws:s3:::reports/jan.csv
because no identity-based policy allows the s3:GetObject action
```

1. **ใคร** ใช่ role ที่คิดไหม ตรวจด้วย `aws sts get-caller-identity`
2. **ทำอะไร** บน **อะไร** เทียบกับ policy ตัวต่อตัว
3. **เพราะอะไร**

| ท้ายข้อความ | แปลว่า | แก้ที่ |
|---|---|---|
| `no identity-based policy allows` | ไม่มีใครอนุญาต | เพิ่ม Allow |
| `with an explicit deny in ...` | มีคนห้าม | หา Deny ในที่ที่บอก เพิ่ม Allow ไม่ช่วย |
| `no ... boundary allows`, `service control policy` | ติดเพดาน | ผู้ดูแลองค์กร |

ไม่ชัดให้ดู **CloudTrail → Event history** ซึ่งบันทึกคำขอและเหตุผล อย่าแก้ด้วยการใส่ `*` ชั่วคราว เพราะมักกลายเป็นถาวร

## GitHub Actions เข้า AWS โดยไม่มี key

```mermaid
sequenceDiagram
  participant G as GitHub Actions
  participant S as AWS STS
  G->>G: ขอ token ที่เซ็นแล้ว บอกว่ามาจาก repo และ branch ไหน
  G->>S: ขอสวม role พร้อม token
  S->>S: ตรวจลายเซ็นและเงื่อนไขใน trust policy
  S-->>G: credential ชั่วคราว
```

สร้างครั้งเดียวต่อบัญชี:

```bash
aws iam create-open-id-connect-provider \
  --url https://token.actions.githubusercontent.com \
  --client-id-list sts.amazonaws.com
```

แล้วสร้าง role ด้วย trust policy ใน [`github-trust.json`](../../labs/aws/iam/github-trust.json) ส่วนสำคัญคือเงื่อนไขนี้

```json
"StringEquals": {
  "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
  "token.actions.githubusercontent.com:sub": "repo:<OWNER>@<OWNER_ID>/<REPO>@<REPO_ID>:ref:refs/heads/main"
}
```

> **รูปแบบ `sub` เปลี่ยนแล้ว** repo ที่สร้างตั้งแต่ 15 กรกฎาคม 2026 มีเลข ID ต่อท้ายชื่อ repo เก่าใช้ `repo:<OWNER>/<REPO>:ref:...` บทความเก่าจะทำให้ได้ `Not authorized to perform sts:AssumeRoleWithWebIdentity` ([GitHub: OIDC reference](https://docs.github.com/en/actions/reference/security/oidc))

หา ID ของตัวเอง:

```bash
gh api repos/<OWNER>/<REPO> --jq '"repo:\(.owner.login)@\(.owner.id)/\(.name)@\(.id)"'
```

ใน workflow:

```yaml
permissions:
  contents: read
  id-token: write # ขอ token ได้ ไม่ได้ให้เขียนอะไร
steps:
  - uses: aws-actions/configure-aws-credentials@<commit SHA> # ดูเลขล่าสุดจากหน้า release
    with:
      role-to-assume: arn:aws:iam::<ACCOUNT_ID>:role/github-deploy
      aws-region: ap-southeast-1
  - run: aws sts get-caller-identity
```

job ที่ระบุ `environment` จะได้ `sub` ลงท้าย `:environment:<ชื่อ>` แทน `:ref:...` trust policy ต้องตรงกัน

## Lab

1. ทายผล policy 15 ข้อ ให้ AWS เป็นคนตัดสิน ไม่สร้างอะไรและไม่มีค่าใช้จ่าย

   ```bash
   labs/aws/iam/quiz.sh
   ```

2. เขียน policy ให้อ่านไฟล์ได้เฉพาะใน `reports/public/` แล้วทดสอบด้วย `aws iam simulate-custom-policy` ทั้งกรณีที่ควรได้และไม่ควรได้
3. ทำ OIDC ให้ repo ของตัวเอง โดย role มีแค่สิทธิ์ที่ไม่อันตราย แล้วให้ workflow พิมพ์ `get-caller-identity`
4. **ทำให้พัง:** รัน workflow เดียวกันจาก branch อื่นที่ไม่ใช่ `main` อ่าน error แล้วหาเหตุการณ์นั้นใน CloudTrail
5. ค้นบัญชีตัวเองว่ามี access key เก่าไหม: `aws iam list-access-keys --user-name <ชื่อ>`

## เช็กความเข้าใจ

1. policy หนึ่ง Allow `s3:*` อีกใบ Deny `s3:DeleteObject` ลบไฟล์ได้ไหม
2. trust policy กับ permissions policy ตอบคำถามอะไร
3. EC2 ต้องอ่าน S3 เพื่อนร่วมงานเสนอใส่ access key ในไฟล์ config ควรตอบอย่างไร

<details><summary>เฉลย</summary>

1. ไม่ได้ Deny ชนะเสมอ
2. ใครสวมได้ และสวมแล้วทำอะไรได้
3. ใช้ IAM role ผ่าน instance profile credential หมุนเอง ไม่มีอะไรให้หลุด และดูได้ว่าเครื่องไหนเรียกใช้
</details>

[← 6.1](1-fundamentals.md) · [ถัดไป: 6.3 VPC →](3-vpc.md)
