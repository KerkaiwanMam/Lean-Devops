# คำถามสัมภาษณ์ รอบ 2: AWS แกนหลัก

ตอบออกเสียงก่อนเปิดดู ข้อละไม่เกิน 2 นาที เฉลยเป็น **โครงคำตอบ** ให้เติมตัวอย่างจาก lab ของตัวเอง โดยเฉพาะบันทึกจาก[โจทย์ 8 สาเหตุ](../lessons/aws/5-linux-troubleshoot.md)

## บัญชีและค่าใช้จ่าย

**1. Region กับ Availability Zone ต่างกันอย่างไร ออกแบบระบบอย่างไรให้รอดเมื่อ AZ ล่ม**

<details><summary>โครงคำตอบ</summary>

Region คือพื้นที่ มีหลาย AZ ที่แยกไฟและ network กัน วางอย่างน้อย 2 AZ มี load balancer ด้านหน้า และ database ที่มีสำเนาอีก AZ

**มักถามต่อ:** ทำไมไม่ใช้สอง Region → ค่าใช้จ่ายและการซิงก์ข้อมูลซับซ้อนกว่ามาก ใช้เมื่อธุรกิจต้องการจริง
</details>

**2. บิล AWS เดือนนี้เพิ่มเท่าตัว หาสาเหตุอย่างไร**

<details><summary>โครงคำตอบ</summary>

Cost Explorer แยกตามบริการ แล้วแยกตาม usage type, Region และ tag หาวันที่เริ่มขึ้น เทียบกับ CloudTrail ว่าใครสร้างอะไร ตัวที่พบบ่อย: NAT Gateway, ข้อมูลออก, disk และ snapshot ค้าง แล้วกันซ้ำด้วย budget กับ tag บังคับ

**มักถามต่อ:** ถ้าเจอเครื่องแปลก ๆ ใน Region ที่ไม่ใช้ → สงสัย key หลุด ให้ทำเป็นเหตุความปลอดภัย
</details>

## IAM

**3. IAM user กับ role ต่างกันอย่างไร**

<details><summary>โครงคำตอบ</summary>

user มีตัวตนและรหัสถาวร role ไม่มีรหัส ผู้ที่ trust policy อนุญาตสวมได้และได้ credential ชั่วคราว โปรแกรมควรใช้ role

**มักถามต่อ:** trust policy กับ permissions policy ต่างกันอย่างไร → ใครสวมได้ กับสวมแล้วทำอะไรได้
</details>

**4. IAM ตัดสินอย่างไรเมื่อมีหลาย policy**

<details><summary>โครงคำตอบ</summary>

เริ่มจากห้าม, explicit deny ชนะเสมอ, SCP และ permissions boundary เป็นเพดาน, แล้วต้องมี Allow อย่างน้อยหนึ่งที่

**มักถามต่อ:** ข้ามบัญชีล่ะ → ต้องอนุญาตทั้งสองฝั่ง
</details>

**5. แอปบน EC2 ได้ `AccessDenied` ตอนอ่าน S3 ไล่อย่างไร**

<details><summary>โครงคำตอบ</summary>

อ่านข้อความให้จบ, ยืนยันตัวตนด้วย `get-caller-identity`, เทียบ action และ ARN (bucket กับ object คนละ ARN), ดูว่าเป็น implicit หรือ explicit deny, ตรวจ bucket policy, SCP และ KMS key แล้วดู CloudTrail

**มักถามต่อ:** ทำไมไม่ใส่ `s3:*` ไปก่อน → มักกลายเป็นถาวร และปิดบังสาเหตุจริง
</details>

**6. ให้ GitHub Actions deploy ขึ้น AWS อย่างปลอดภัยอย่างไร**

<details><summary>โครงคำตอบ</summary>

OIDC: GitHub ออก token, trust policy ตรวจ `aud` และ `sub` ให้ตรง repo และ branch, ได้ credential ชั่วคราว สิทธิ์แคบเท่าที่ deploy ใช้

**มักถามต่อ:** ถ้าไม่ตรวจ `sub` → repo ของคนอื่นสวม role เราได้
</details>

## VPC

**7. อะไรทำให้ subnet เป็น public**

<details><summary>โครงคำตอบ</summary>

route ไป Internet Gateway ส่วนเครื่องจะเข้าถึงได้จริงต้องมี public IP, SG และ NACL อนุญาตด้วย

**มักถามต่อ:** database ควรอยู่ไหน → private รับเฉพาะจาก SG ของแอป
</details>

**8. Security group กับ NACL ต่างกันอย่างไร**

<details><summary>โครงคำตอบ</summary>

SG ติดเครื่อง stateful อนุญาตอย่างเดียว NACL ติด subnet stateless อนุญาตและห้าม เรียงเลข ใช้ SG เป็นหลัก

**มักถามต่อ:** NACL เปิดขาเข้า 443 อย่างเดียว เว็บใช้ได้ไหม → ไม่ได้ ต้องเปิด ephemeral port ขาออก
</details>

**9. private subnet ต้องโหลดไฟล์จาก S3 วันละหลาย TB ค่า NAT แพงมาก ทำอย่างไร**

<details><summary>โครงคำตอบ</summary>

gateway endpoint ของ S3 ไม่คิดเงินเพิ่ม traffic ไม่ผ่าน NAT ตรวจว่า route table ของ subnet นั้นผูกแล้ว

**มักถามต่อ:** บริการอื่นล่ะ → interface endpoint ซึ่งมีค่าใช้จ่าย ต้องคำนวณเทียบ
</details>

## EC2 และการไล่ปัญหา

**10. เว็บบน EC2 เข้าไม่ได้ ไล่อย่างไร**

<details><summary>โครงคำตอบ</summary>

ถามอาการและสิ่งที่เปลี่ยนล่าสุด, ยืนยัน IP หรือ DNS, แยก timeout (network) refused (เครื่อง) 5xx (แอป), แล้วตรวจ route, SG, NACL หรือ `ss` กับ log ตามชั้น เล่าหนึ่งข้อที่แก้ใน lab พร้อมหลักฐาน

**มักถามต่อ:** timeout แต่ Session Manager เข้าได้ → ขาออกยังดี มองที่ SG ขาเข้า NACL และ IP
</details>

**11. ทำไมใช้ Session Manager แทน SSH และต้องมีอะไรบ้าง**

<details><summary>โครงคำตอบ</summary>

ไม่เปิด port ขาเข้า, ใช้ IAM และ MFA, มีบันทึก ต้องมี agent, IAM role และทางออก 443

**มักถามต่อ:** ใน subnet ที่ออกเน็ตไม่ได้ → interface endpoint
</details>

**12. stop, reboot และ terminate ต่างกันอย่างไร**

<details><summary>โครงคำตอบ</summary>

reboot เครื่องเดิม IP เดิม, stop/start อาจย้ายเครื่องจริงและ public IP เปลี่ยน ข้อมูล EBS อยู่, terminate หายถาวร

**มักถามต่อ:** stop แล้วยังเสียอะไร → disk และ Elastic IP
</details>

**13. เลือก On-Demand, Savings Plans หรือ Spot**

<details><summary>โครงคำตอบ</summary>

Spot สำหรับงานที่ถูกขัดได้ เพราะเตือนแค่ 2 นาที, Savings Plans สำหรับส่วนที่เปิดตลอด, On-Demand สำหรับที่เหลือ วัดการใช้จริงก่อนผูกสัญญา

**มักถามต่อ:** ลดขนาดเครื่องก่อนหรือซื้อสัญญาก่อน → ลดขนาดก่อน
</details>

**14. เครื่องตระกูล t ช้าลงทุกบ่าย แต่ CPU ไม่ถึง 100%**

<details><summary>โครงคำตอบ</summary>

CPU credit หมดในโหมด standard ดู `CPUCreditBalance` ทางแก้: หางานที่กิน CPU, ใช้ unlimited โดยรู้ว่ามีค่าเพิ่ม, หรือย้ายไปตระกูล m

**มักถามต่อ:** ถ้า credit ยังเหลือ → ดู disk, RAM และระบบปลายทาง
</details>

## โจทย์สถานการณ์ 10 นาที

> แอปภายในบริษัทรันบน EC2 เครื่องเดียว มี public IP เปิด port 22 ให้ทุกคน และมี access key ในไฟล์ `.env` ให้เสนอแผนแก้ โดยระบบหยุดได้ไม่เกิน 15 นาที

คำตอบที่ดีเรียงตามความเสี่ยง ไม่ใช่ตามความเท่ของเครื่องมือ

<details><summary>โครงคำตอบ</summary>

1. **วันนี้ ไม่ต้องหยุดระบบ:** ติด IAM role ที่มีสิทธิ์แคบ ให้แอปใช้ role แทน key แล้วปิด key และตรวจ CloudTrail ว่าเคยถูกใช้ผิดปกติไหม, เปิด Session Manager แล้วปิด port 22
2. **สัปดาห์นี้:** ทดสอบ backup ด้วยการกู้จริง, เขียนการติดตั้งเป็น user data หรือ image
3. **ถัดไป:** สร้างชุดใหม่ใน private subnet หลัง load balancer ทดสอบแล้วค่อยสลับ DNS เก็บเครื่องเดิมไว้ย้อนกลับ
4. บอกสิ่งที่ยังไม่รู้และต้องถาม เช่น ใครใช้ ข้อมูลสำคัญแค่ไหน มีค่าใช้จ่ายได้เท่าไร
</details>

ให้คะแนนตัวเองด้วย[เกณฑ์ของรอบ 1](round-1.md#ให้คะแนนตัวเอง)
