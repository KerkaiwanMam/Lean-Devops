# บทที่ 3: Git และ Python

**เป้าหมาย:** ทำงานร่วมกับทีมผ่าน pull request ได้ และมีแอป `demo` ที่ทุกบทถัดไปจะใช้

## 3.1 Git ที่ต้องเข้าใจจริง

- commit คือ **snapshot** ของทั้งโปรเจกต์ ส่วน branch คือ **ป้ายชื่อ** ที่ชี้ไปยัง commit เข้าใจสองข้อนี้แล้วคำสั่งที่เหลือจะมีเหตุผล
- สามพื้นที่: working tree → staging (`git add`) → repository (`git commit`)
- `merge` เก็บประวัติตามจริง ส่วน `rebase` เขียนประวัติใหม่ให้เป็นเส้นตรง **อย่า rebase branch ที่คนอื่นใช้อยู่**

| สถานการณ์ | คำสั่ง |
|---|---|
| ย้อน commit ที่ push ไปแล้ว | `git revert <sha>` |
| ย้อน commit ในเครื่อง แต่เก็บงานไว้ | `git reset --soft HEAD~1` |
| ทำ commit หาย | `git reflog` |
| หาว่า commit ไหนทำพัง | `git bisect` |

ถ้า commit secret ไปแล้ว **ให้ยกเลิก secret นั้นทันที** การลบออกจากไฟล์ไม่พอ เพราะยังอยู่ในประวัติ

## 3.2 Trunk-based development

DORA อธิบายว่าเป็นการใช้ branch อายุสั้น มี branch ที่ยังทำอยู่จำนวนน้อย และแทบไม่มีช่วง code freeze ถือเป็นส่วนหนึ่งของ continuous delivery ([DORA](https://dora.dev/capabilities/continuous-delivery/))

ในทางปฏิบัติ:

- แตก branch จาก `main` ทำงานเล็ก ๆ แล้ว merge กลับภายในหนึ่งถึงสองวัน
- `main` ต้อง deploy ได้เสมอ
- งานที่ยังไม่เสร็จให้ซ่อนหลัง **feature flag** ไม่ใช่เก็บไว้ใน branch นาน ๆ
- ตั้ง branch protection ให้ต้องผ่าน CI และ review ก่อน merge

## 3.3 Python สำหรับงาน DevOps

ไม่ต้องรู้ลึกเท่านักพัฒนา แต่ต้องทำสิ่งเหล่านี้ได้:

- อ่านและเขียน JSON กับ YAML
- เรียก HTTP API พร้อมตั้ง **timeout** และ retry
- รับ argument ด้วย `argparse` และคืน exit code ที่ถูกต้อง
- แยก dependency ด้วย virtual environment
- เขียน test ด้วย `pytest`

[roadmap.sh](https://roadmap.sh/devops/how-to-become-devops-engineer) แนะนำให้เริ่มจาก Python หรือ Go ถ้าเขียนภาษาอื่นคล่องอยู่แล้ว ใช้ภาษานั้นไปก่อนได้

## Lab: สร้างแอป `demo`

เขียน HTTP API ตามสเปกนี้ ด้วย Flask หรือ framework ที่ถนัด:

| Endpoint | ผลลัพธ์ |
|---|---|
| `GET /healthz` | `{"status":"ok"}` |
| `GET /metrics` | metric แบบ Prometheus รวมถึง counter `http_requests_total` ที่มี label `path` และ `code` (ใช้ library `prometheus-client`) |
| `GET /version` | เวอร์ชันจากตัวแปร `APP_VERSION` |
| `POST /links`, `GET /links/<id>` | ย่อและเปิด URL เก็บใน memory ก่อน |

ข้อกำหนด:

- ไฟล์หลักชื่อ `app.py` ฟังที่ `0.0.0.0` port มาจากตัวแปร `PORT` ค่าเริ่มต้น `8080`
- label `path` ใช้รูปแบบ route เช่น `/links/<id>` **ไม่ใช่ URL จริง** มิฉะนั้นจำนวน time series จะโตไม่จำกัด
- log ออก stdout
- มี `requirements.txt` และ test อย่างน้อย 3 ตัว

ติดตรงไหนให้ดูตัวอย่างที่ [`labs/demo`](../labs/demo) หลังลองเองแล้ว บท 4 และ 5 ใช้แอปนี้ต่อ

แล้วส่งงานผ่าน pull request ใน repo ของตัวเอง โดยแยกอย่างน้อย 3 PR

**ทำให้พัง:** สร้าง merge conflict ระหว่าง 2 branch แล้วแก้ จากนั้น `git reset --hard HEAD~1` ทิ้ง commit หนึ่ง แล้วกู้กลับด้วย `reflog`

## เช็กความเข้าใจ

1. เมื่อไรใช้ `revert` และเมื่อไรใช้ `reset`
2. จะ merge งานที่ยังไม่เสร็จเข้า `main` อย่างปลอดภัยได้อย่างไร
3. push API key ขึ้น repo สาธารณะโดยไม่ตั้งใจ ต้องทำอะไรเป็นอย่างแรก

<details><summary>เฉลย</summary>

1. revert ใช้กับสิ่งที่ push แล้ว เพราะสร้าง commit ใหม่มาหักล้าง reset ใช้กับงานในเครื่องที่ยังไม่แชร์
2. ซ่อนหลัง feature flag ที่ปิดไว้ และต้องผ่าน test
3. ยกเลิก key ที่ผู้ให้บริการทันที แล้วจึงตรวจการใช้งานและล้างประวัติ
</details>

## แหล่งเรียน

- [Pro Git](https://git-scm.com/book/en/v2): ฟรีทั้งเล่ม อ่านบท Git Basics และ Git Branching ก่อน
- [MIT Missing Semester 2026](https://missing.csail.mit.edu/2026/): Version Control and Git
- [Python Tutorial](https://docs.python.org/3/tutorial/)

[← ก่อนหน้า](02-networking.md) · [ถัดไป: Docker →](04-containers.md)
