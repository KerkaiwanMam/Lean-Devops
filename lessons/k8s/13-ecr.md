# 8.13 ECR: เก็บ image, ลบของเก่า, สแกน

**จบตอนนี้ทำได้:** ส่ง image ขึ้น ECR ด้วยสิทธิ์ชั่วคราว ตั้งกฎลบของเก่าที่ไม่ลบของที่ production ใช้ และรู้ว่าการสแกนแบบไหนเห็นอะไร

**เวลา:** ประมาณ 2 ชั่วโมง · **ต้องรู้ก่อน:** [5.5](../cicd/5-build-publish.md), [8.12](12-aws-choices.md) · **ค่าใช้จ่าย:** ไม่มี

## 1. ใช้ GHCR อยู่แล้ว ย้ายทำไม

ไม่ต้องย้ายถ้ายังใช้ได้ดี ECR คุ้มเมื่อรันบน AWS เพราะ

- **ไม่มีรหัสผ่านของ registry ใน cluster** node ดึง image ด้วย IAM role ไม่ต้องมี `imagePullSecrets`
- อยู่ region เดียวกัน จึงเร็วและไม่เสียค่าส่งข้อมูลข้าม region
- ใช้สิทธิ์และบันทึกการใช้งานชุดเดียวกับที่เหลือของ AWS

ค่าเก็บ $0.10 ต่อ GB ต่อเดือน ดูน้อย แต่ทีมที่ build วันละ 20 ครั้ง ครั้งละ 200 MB และไม่เคยลบ จะมีราว 120 GB เพิ่มทุกเดือน

## 2. ส่ง image ขึ้นไป

```text
123456789012.dkr.ecr.ap-southeast-1.amazonaws.com/lean-devops-eks/demo:v1
└─ เลขบัญชี ──┘         └── region ───┘              └── repository ──┘ └ tag
```

ต้องสร้าง repository ก่อน push ต่างจาก Docker Hub ที่สร้างให้เอง

```bash
aws ecr get-login-password \
  | docker login --username AWS --password-stdin 123456789012.dkr.ecr.ap-southeast-1.amazonaws.com
docker push 123456789012.dkr.ecr.ap-southeast-1.amazonaws.com/lean-devops-eks/demo:v1
```

`get-login-password` แลกสิทธิ์ IAM เป็นรหัสที่ใช้ได้ **12 ชั่วโมง** CI ที่ login ค้างไว้ข้ามวันจึงพังตอนเช้า ใน GitHub Actions ใช้ OIDC แบบ[ตอน 5.7](../cicd/7-security.md) แล้วเรียกคำสั่งเดียวกัน ไม่ต้องมี access key

## 3. tag ต้องเปลี่ยนไม่ได้

```hcl
image_tag_mutability = "IMMUTABLE"
```

ถ้าเปลี่ยนได้ `v1` ของวันนี้กับเมื่อวานอาจเป็นคนละตัว Pod ที่เปิดใหม่ตอนตีสามจะได้ของที่ไม่มีใครทดสอบ และย้อนกลับไป `v1` ก็ไม่ได้ของเดิม เปิดแล้ว push ซ้ำ tag เดิมจะได้ `ImageTagAlreadyExistsException` ซึ่งเป็นสิ่งที่ต้องการ

ใครต้องการ tag ที่เลื่อนได้บางตัว เช่น `latest` สำหรับ cache ใช้ `IMMUTABLE_WITH_EXCLUSION` แล้วระบุเฉพาะ tag นั้น ([เอกสาร](https://docs.aws.amazon.com/cli/latest/reference/ecr/put-image-tag-mutability.html))

## 4. กฎลบของเก่า และวิธีที่ลบ production

กฎที่เห็นในบทความบ่อยที่สุดคือ "เก็บ 10 ตัวล่าสุด" ลองกับรายการตัวอย่าง

```console
$ ./registry/lifecycle.py drills/lifecycle-a.json
เก็บ        0 วัน  (ไม่มี tag)
เก็บ        1 วัน  pr-128
  ...
เก็บ       18 วัน  pr-121
ลบ กฎ 1    20 วัน  v1.5.0         <- staging ใช้อยู่
ลบ กฎ 1    30 วัน  pr-120
ลบ กฎ 1    45 วัน  v1.4.0         <- production ใช้อยู่
ลบ กฎ 1    90 วัน  v1.3.0

เก็บ 10 ลบ 4  อันตราย: ลบ image ที่ใช้งานอยู่ 2 ตัว
```

pull request build บ่อยกว่าปล่อยจริง 10 ตัวล่าสุดจึงเป็นของ PR เกือบหมด **ECR ไม่รู้ว่าใครใช้ image อยู่**

อาการร้ายตรงที่มาช้า Pod ที่เปิดอยู่ไม่เป็นอะไร จนวันที่เครื่องถูกเปลี่ยนแล้วต้องดึงใหม่ จึงได้ `ImagePullBackOff` ในวันที่ไม่มีใคร deploy

แบบที่ถูกแยกกฎตามชนิดของ image ([`infra/lifecycle.json`](../../labs/eks/infra/lifecycle.json))

| ลำดับ | image | เก็บ |
|---|---|---|
| 1 | ปล่อยจริง ขึ้นต้นด้วย `v` | 30 ตัวล่าสุด |
| 2 | จาก PR ขึ้นต้นด้วย `pr-` | 14 วัน |
| 3 | ไม่มี tag | 1 วัน |

```console
$ ./registry/lifecycle.py infra/lifecycle.json
  ...
เก็บ 11 ลบ 3
```

วิธีที่ ECR คิด ([เอกสาร](https://docs.aws.amazon.com/AmazonECR/latest/userguide/LifecyclePolicies.html))

- เลขน้อยมาก่อน image ที่เข้าข่ายกฎเลขน้อยแล้ว กฎเลขมากลบไม่ได้
- `tagStatus: any` ต้องอยู่ท้ายสุด
- ใส่หลายคำใน `tagPrefixList` แปลว่าต้องมี**ครบทุกคำ** ไม่ใช่คำใดคำหนึ่ง
- ลบจริงภายใน 24 ชั่วโมง ไม่ใช่ทันที
- image ที่ manifest list อ้างถึงลบไม่ได้จนกว่าตัว list จะถูกลบ (image หลายสถาปัตยกรรมเป็นแบบนี้)

ตัวจำลองใน lab ย่อกฎเหล่านี้ไว้ให้ลองคิด **ก่อนใช้กับของจริงให้ถาม AWS เสมอ**

```bash
aws ecr start-lifecycle-policy-preview --repository-name lean-devops-eks/demo \
  --lifecycle-policy-text file://infra/lifecycle.json
aws ecr get-lifecycle-policy-preview --repository-name lean-devops-eks/demo
```

## 5. สแกน

| | Basic | Enhanced |
|---|---|---|
| เห็น | แพ็กเกจของระบบปฏิบัติการ | ระบบปฏิบัติการ **และ** ไลบรารีของแอป |
| สแกนเมื่อ | ตอน push หรือสั่งเอง | ตอน push และซ้ำเมื่อมีช่องโหว่ใหม่ |
| ค่าใช้จ่าย | ไม่คิดเพิ่ม | คิดตาม Amazon Inspector |

ที่มา: [เอกสาร ECR](https://docs.aws.amazon.com/AmazonECR/latest/userguide/image-scanning.html) ข้อที่มักเข้าใจผิดสองข้อ

- **Basic ไม่เห็น Flask รุ่นเก่า** lab นี้เปิด Basic จึงยังต้องใช้ Trivy ใน CI จาก[ตอน 3.7](../docker/7-registry-security.md)
- **สแกนแล้วไม่ได้ห้ามใช้** ECR รายงานอย่างเดียว ตัวที่หยุดต้องเป็น CI หรือ policy ของ cluster

## สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- **ทดสอบแล้ว:** repository และกฎ สร้างได้กับ AWS จำลอง ผลของกฎมาจากตัวจำลองของ lab ที่เขียนตามเอกสาร
- **ยังไม่ได้ทดสอบ:** push, สแกน และการลบจริงบน AWS ผลจริงให้ยึด `start-lifecycle-policy-preview`

## แบบฝึก

1. เพิ่ม image `v2.0.0` อายุ 0 วันใน `registry/images.json` แล้วทำนายผลก่อนรัน
2. เขียนกฎเก็บ image ที่ขึ้นต้นด้วย `hotfix-` ไว้ 90 วัน วางลำดับไหน เพราะอะไร
3. **โจทย์ซ่อม:** `drills/lifecycle-b.json` ใครบางคนลดค่าใช้จ่ายด้วยการเก็บ "เฉพาะเวอร์ชันล่าสุด" หาว่าพังอะไร แล้วแก้โดยยังลบของเก่าอยู่
4. **ทำให้พัง:** รวม `v` กับ `pr-` ไว้ใน `tagPrefixList` เดียวกัน รันแล้วอธิบายว่าทำไมไม่ลบอะไรเลย

<details><summary>เฉลยข้อ 2–4</summary>

2. ลำดับไหนก็ได้ที่เลขไม่ซ้ำ เพราะ prefix ไม่ทับกับกฎอื่น ที่สำคัญคือต้องอยู่ก่อน `any` ถ้ามี
3. `v1.4.0` ที่ production ใช้ถูกลบ เพราะ `v1.5.0` บน staging ใหม่กว่า **เวอร์ชันล่าสุดไม่ใช่เวอร์ชันที่ใช้อยู่** ตั้งให้มากพอที่จะย้อนกลับได้ เช่น 30 ตัว ส่วนที่กินพื้นที่จริงคือ image ของ PR
4. ไม่มี image ไหนที่มีทั้ง tag `v...` และ `pr-...` พร้อมกัน กฎจึงไม่จับใคร ต้องแยกเป็นสองกฎ
</details>

## เช็กความเข้าใจ

1. CI ที่ใช้ได้ทั้งวัน พอเช้าวันถัดมา push ไม่ได้ ดูอะไรก่อน
2. ทำไมลบ image ที่ใช้อยู่แล้วเว็บยังไม่ล่มทันที
3. Basic scan ผ่านหมด แปลว่าแอปปลอดภัยไหม

<details><summary>เฉลย</summary>

1. รหัสจาก `get-login-password` หมดอายุใน 12 ชั่วโมง login ใหม่ทุก job
2. เครื่องที่รันอยู่มี image แล้ว จะพังเมื่อ Pod ไปเปิดบนเครื่องใหม่
3. ไม่ เห็นเฉพาะแพ็กเกจของระบบปฏิบัติการ ไม่เห็นไลบรารีของแอป
</details>

## อ่านต่อ

- [Lifecycle policies](https://docs.aws.amazon.com/AmazonECR/latest/userguide/LifecyclePolicies.html) · [Image scanning](https://docs.aws.amazon.com/AmazonECR/latest/userguide/image-scanning.html)

[← 8.12](12-aws-choices.md) · [ถัดไป: สร้าง EKS ด้วย Terraform →](14-eks.md)
