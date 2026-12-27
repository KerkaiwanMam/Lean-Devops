# บทที่ 9: GitOps และการปล่อยเวอร์ชัน

**เป้าหมาย:** ให้ Git เป็นที่เดียวที่บอกว่าอะไรรันอยู่ และปล่อยเวอร์ชันใหม่โดยจำกัดความเสียหายได้

## 9.1 หลัก 4 ข้อของ GitOps

จาก [OpenGitOps](https://opengitops.dev/):

1. **Declarative** สภาพที่ต้องการเขียนแบบประกาศ
2. **Versioned and immutable** เก็บแบบมีเวอร์ชันและแก้ย้อนหลังไม่ได้ การใช้ tag `latest` จึงผิดหลักนี้ เพราะย้อนกลับไม่ได้
3. **Pulled automatically** agent เป็นฝ่ายดึงเอง
4. **Continuously reconciled** เทียบกับของจริงและแก้ให้ตรงกันตลอด

## 9.2 Push กับ Pull

| | CI สั่ง `kubectl apply` (push) | Argo CD หรือ Flux (pull) |
|---|---|---|
| สิทธิ์เข้า cluster | CI ต้องถือ | อยู่ใน cluster ไม่ต้องให้ CI |
| มีคนแก้ cluster ด้วยมือ | ไม่มีใครรู้ | ตรวจพบ และแก้กลับได้ |
| Rollback | รัน pipeline เก่าใหม่ | `git revert` |

โครงที่ใช้บ่อย: repo ของแอปสร้าง image → CI เปิด PR แก้ tag ใน repo ของ config → merge → Argo CD ปรับ cluster

## 9.3 ค่าเริ่มต้นของ Argo CD ที่ต้องรู้

ค่าเริ่มต้นออกแบบให้ปลอดภัย จึงไม่ทำสองอย่างนี้ให้ ([Argo CD](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/)):

- `prune` ปิด: ลบไฟล์ออกจาก Git แล้ว ของใน cluster **ยังอยู่**
- `selfHeal` ปิด: มีคนแก้ cluster ด้วยมือ จะขึ้น OutOfSync แต่ **ไม่แก้กลับให้**

เปิดเมื่อเข้าใจผลแล้ว ถ้าไม่เปิด `selfHeal` จะยังไม่ครบหลักข้อ 4

**Secret ใน GitOps:** ห้ามเก็บเป็น plain text ใน Git ใช้ External Secrets Operator ดึงจาก secret manager หรือเข้ารหัสด้วย SOPS หรือ Sealed Secrets

## 9.4 วิธีปล่อยเวอร์ชัน

| วิธี | ทำงานอย่างไร | ข้อแลกเปลี่ยน |
|---|---|---|
| Rolling update | เปลี่ยน Pod ทีละส่วน (ค่าเริ่มต้น) | ง่าย แต่สองเวอร์ชันทำงานพร้อมกันชั่วคราว |
| Blue-green | เปิดชุดใหม่ครบแล้วสลับทีเดียว | ย้อนเร็ว แต่ใช้ทรัพยากรสองเท่า |
| Canary | ให้ผู้ใช้ส่วนน้อยลองก่อนแล้วค่อยเพิ่ม | เสี่ยงน้อยที่สุด แต่ต้องมี metric ที่ดี |
| Feature flag | deploy แล้วแต่ยังไม่เปิดให้ใช้ | แยก deploy ออกจาก release แต่ต้องคอยลบ flag เก่า |

[Argo Rollouts](https://argo-rollouts.readthedocs.io/en/stable/concepts/) ทำ blue-green และ canary พร้อมตรวจ metric แล้วเดินหน้าหรือยกเลิกให้เอง เอกสารแนะนำว่า blue-green เริ่มง่ายกว่า

**Database คือส่วนที่ยากที่สุด** เวอร์ชันเก่าและใหม่ใช้ schema เดียวกันระหว่างปล่อย จึงใช้แบบ **expand/contract**: เพิ่ม column ใหม่ → ปล่อยโค้ดที่ใช้ได้ทั้งสองแบบ → ย้ายข้อมูล → ค่อยลบของเก่าในรอบถัดไป

## Lab

1. ติดตั้ง Argo CD ใน kind แล้วชี้ไปที่ repo config
2. ปล่อยเวอร์ชันใหม่ด้วย PR เท่านั้น แล้ว rollback ด้วย `git revert` พร้อมจับเวลา ค่านี้ใกล้เคียง failed deployment recovery time ในบท 0
3. **ทำให้พัง:** `kubectl scale` ด้วยมือ ทั้งตอนปิดและเปิด `selfHeal` แล้วเทียบผล
4. ทำ canary ด้วย Argo Rollouts กับเวอร์ชันที่ตอบ 500 บางส่วน แล้วยกเลิก (ตรวจ metric อัตโนมัติได้หลังจบบท 10)

## เช็กความเข้าใจ

1. บอกหลัก GitOps ทั้ง 4 ข้อ
2. ลบ manifest จาก Git แล้ว แต่ Pod ยังอยู่ เพราะอะไร
3. จะเปลี่ยนชื่อ column โดยไม่หยุดระบบได้อย่างไร

<details><summary>เฉลย</summary>

1. Declarative, Versioned and immutable, Pulled automatically, Continuously reconciled
2. `prune` ปิดเป็นค่าเริ่มต้น
3. expand/contract: เพิ่มชื่อใหม่ เขียนทั้งสองที่ ย้ายข้อมูล เปลี่ยนไปอ่านจากที่ใหม่ แล้วจึงลบของเก่า
</details>

[← ก่อนหน้า](08-kubernetes.md) · [ถัดไป: Observability และ SRE →](10-observability-sre.md)
