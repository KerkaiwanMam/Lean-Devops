# 6.11 Route 53, CloudFront และ ACM

**จบตอนนี้ทำได้:** ผูกชื่อ domain กับระบบ เปิด HTTPS ที่ต่ออายุเอง ใช้ DNS ย้ายระบบทีละน้อย และวางเว็บ static หน้า bucket ที่ปิดสาธารณะ

พื้นฐาน DNS และ TLS อยู่ใน[บท 2](../02-networking.md) ตอนนี้เป็นส่วนของ AWS

## สามบริการทำงานร่วมกัน

```mermaid
flowchart LR
  U[ผู้ใช้] -- 1 ชื่อนี้อยู่ไหน --> R[Route 53]
  U -- 2 HTTPS --> C[CloudFront<br/>จุดใกล้ผู้ใช้]
  C -- ไม่มีใน cache --> S[S3 ปิดสาธารณะ]
  C -- /api --> A[ALB]
  M[ACM certificate] -.-> C
  M -.-> A
```

| บริการ | คือ | เหมือนกับ |
|---|---|---|
| **Route 53** | DNS และตรวจสุขภาพปลายทาง | สมุดโทรศัพท์ที่รู้ว่าเบอร์ไหนโทรไม่ติด |
| **CloudFront** | CDN เก็บสำเนาไว้ใกล้ผู้ใช้ | สาขาย่อยที่มีของขายดีพร้อมหยิบ |
| **ACM** | ออกและต่ออายุ certificate | ฝ่ายทำบัตรประจำตัวให้เว็บ |

## Route 53

**Hosted zone** คือสมุดของ domain หนึ่งชื่อ ราคา $0.50 ต่อเดือนต่อ zone ไม่คิดถ้าลบภายใน 12 ชั่วโมง ([ราคา](https://aws.amazon.com/route53/pricing/)) ตัว domain ซื้อแยก

### Alias กับ CNAME

| | CNAME | Alias |
|---|---|---|
| ใช้กับ `example.com` เปล่า ๆ | **ไม่ได้** | ได้ |
| ชี้ไปไหนได้ | ชื่ออะไรก็ได้ | ทรัพยากรของ AWS ที่รองรับ |
| ค่า query | คิด | ไม่คิด |

ชี้ไป ALB หรือ CloudFront ใช้ **Alias** ([เทียบ](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resource-record-sets-choosing-alias-non-alias.html)) อย่าใส่ IP ของ ALB ตรง ๆ เพราะเปลี่ยนได้

### Routing policy

| แบบ | ใช้เมื่อ |
|---|---|
| **Simple** | ปลายทางเดียว |
| **Weighted** | แบ่งตามสัดส่วน เช่น ย้ายระบบทีละ 10% |
| **Failover** | ตัวหลักป่วยแล้วไปตัวสำรอง |
| **Latency** | หลาย Region ไปที่เร็วสุด |
| **Geolocation** | ตามประเทศของผู้ใช้ เช่น กฎหมายหรือภาษา |

**DNS สลับไม่ทันที** ผู้ใช้และระบบระหว่างทางจำคำตอบเก่าไว้ตาม **TTL** ก่อนย้ายระบบให้ลด TTL เหลือ 60 วินาที **ล่วงหน้าอย่างน้อยเท่า TTL เดิม** แล้วเผื่อว่าบางรายไม่ทำตาม อย่าปิดระบบเก่าทันที

DNS จึงเหมาะกับสลับระหว่าง Region หรือระบบ ส่วนเครื่องล่มให้เป็นหน้าที่ของ load balancer

## ACM

- certificate สาธารณะ **ไม่มีค่าใช้จ่าย** ([ราคา](https://aws.amazon.com/certificate-manager/pricing/))
- เลือก **DNS validation** แล้วปล่อย CNAME นั้นไว้ตลอด ACM จะต่ออายุเองตราบที่ certificate ยังถูกใช้อยู่ ส่วนการยืนยันทางอีเมลกำลังทยอยเลิกในปี 2027 ([ACM](https://docs.aws.amazon.com/acm/latest/userguide/acm-certificate-characteristics.html))
- **ใช้กับ CloudFront ต้องขอใน `us-east-1`** ใช้กับ ALB ต้องขอใน Region เดียวกับ ALB ([เงื่อนไข](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/cnames-and-https-requirements.html)) เป็นสาเหตุอันดับหนึ่งของ "หา certificate ไม่เจอในรายการ"
- certificate หมดอายุทั้งที่ต่อเองได้ มักเพราะมีคนลบ CNAME ทิ้งเพราะ "ไม่รู้ว่าใช้ทำอะไร"

## CloudFront

**เก็บไว้นานแค่ไหน** กำหนดด้วย header `Cache-Control` จากต้นทาง

| ไฟล์ | ตั้ง | เพราะ |
|---|---|---|
| `app.3f9a1c.js` ชื่อมี hash | `max-age=31536000, immutable` | เนื้อหาเปลี่ยน ชื่อเปลี่ยน |
| `index.html` | `max-age=60` | ชื่อเดิม ต้องเห็นของใหม่เร็ว |
| ข้อมูลส่วนตัว | `private, no-store` | ห้าม cache ที่กลาง |

- **Invalidation** คือสั่งลบ cache 1,000 path แรกต่อเดือนไม่คิดเงิน ([ราคา](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/PayingForInvalidation.html)) แต่ไฟล์ชื่อมี hash ดีกว่า เพราะ cache ใน browser ของผู้ใช้เราสั่งลบไม่ได้
- **ห้าม cache คำตอบที่ขึ้นกับผู้ใช้** ตั้ง cache key ผิด ผู้ใช้ A อาจเห็นข้อมูลของ B

### เว็บ static ที่ bucket ไม่สาธารณะ: OAC

**Origin Access Control (OAC)** ให้ CloudFront เซ็นคำขอไป S3 แล้ว bucket รับเฉพาะ distribution ของเรา

```json
{
  "Effect": "Allow",
  "Principal": { "Service": "cloudfront.amazonaws.com" },
  "Action": "s3:GetObject",
  "Resource": "arn:aws:s3:::BUCKET/*",
  "Condition": {
    "StringEquals": { "AWS:SourceArn": "arn:aws:cloudfront::<ACCOUNT_ID>:distribution/<DISTRIBUTION_ID>" }
  }
}
```

ถ้าไม่มี `Condition` distribution ของ **ใครก็ได้** จะดึงไฟล์จาก bucket เราได้ บทความเก่าใช้ *OAI* ซึ่ง AWS จัดเป็นแบบเดิมที่ไม่แนะนำแล้ว ([OAC](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html))

## Lab

**ค่าใช้จ่าย:** ส่วน A ไม่มี ส่วน B ขึ้นกับแผนของบัญชี CloudFront แบบจ่ายตามใช้มีโควตาฟรีรายเดือน ส่วนแผนเหมาจ่าย $0 ใช้กับบัญชี Free Tier ไม่ได้ตามหน้าหนึ่งของ AWS ให้ดูใน console ก่อนกดสร้าง ([ราคา](https://aws.amazon.com/cloudfront/pricing/)) **lab นี้ผมยังไม่ได้รัน**

**A. อ่านของจริงด้วย `dig` และ `curl`**

```bash
dig +noall +answer www.amazon.com        # ตามรอย CNAME และ TTL
dig +noall +answer www.amazon.com        # รันซ้ำ TTL ลดลงไหม
curl -sI https://aws.amazon.com/ | grep -i -E 'x-cache|cache-control|age|via'
```

`x-cache: Hit` แปลว่าได้จาก CDN `Miss` แปลว่าไปถามต้นทาง

**B. เว็บ static หลัง CloudFront** ทำใน console ต่อจาก bucket ในตอน 6.6

1. upload `index.html` แล้วยืนยันว่าเปิดจาก URL ของ S3 ตรง ๆ **ไม่ได้**
2. สร้าง distribution เลือก bucket เป็น origin เลือก OAC และตั้ง default root object เป็น `index.html`
3. วาง bucket policy **รวมกับ** ของเดิม อย่าทับ statement ที่ห้าม HTTP
4. เปิดจาก `*.cloudfront.net` ได้ ดู `x-cache` ครั้งแรกกับครั้งที่สอง
5. **ทำให้พัง:** แก้ `index.html` แล้วเปิดใหม่ทันที ทำไมยังเห็นของเก่า แก้สองวิธี แล้วบอกว่าวิธีไหนเหมาะกับงานจริง
6. ลบ distribution (ต้อง disable และรอก่อน) แล้วลบ bucket ด้วย `down.sh`

**C. มี domain อยู่แล้ว (ไม่บังคับ):** ขอ certificate, ผูกกับ ALB ของตอน 6.10 ที่ port 443 และทำ weighted record ไปสองปลายทาง 90/10 นับสัดส่วนด้วย `dig` 50 ครั้ง

## เช็กความเข้าใจ

1. ขอ certificate ใน `ap-southeast-1` แล้วหาไม่เจอใน CloudFront
2. ย้ายระบบคืนนี้ TTL เป็น 86400 มีปัญหาอะไร
3. deploy เว็บแล้วผู้ใช้บางคนหน้าขาว เพราะ `index.html` เก่าเรียกไฟล์ JS ที่ถูกลบ กันอย่างไร

<details><summary>เฉลย</summary>

1. CloudFront ใช้ certificate จาก `us-east-1` เท่านั้น
2. บางรายจะไปที่เก่าต่อได้อีกหนึ่งวัน ต้องลด TTL ล่วงหน้าหนึ่งวัน หรือเปิดระบบเก่าคู่ไปก่อน
3. อย่าลบไฟล์ชุดเก่าทันที, `index.html` อายุสั้น, upload ไฟล์ที่มี hash ก่อนแล้วค่อยเปลี่ยน `index.html`
</details>

[← 6.10](10-auto-scaling.md) · [สอบจบบท 6](../06-cloud.md#สอบจบบท) · [ถัดไป: บท 7 IaC →](../07-iac.md)
