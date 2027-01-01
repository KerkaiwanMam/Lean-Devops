# บทที่ 3: Git และ Python

**เป้าหมาย:** ทำงานร่วมกับทีมผ่าน pull request ได้ และมีแอป `demo` ที่ทุกบทถัดไปจะใช้

## Git

เรียนตามลำดับ ตอนละประมาณ 1.5–2 ชั่วโมงรวม lab

| ตอน | เรียนแล้วทำอะไรได้ |
|---|---|
| [3.1 Git ทำงานอย่างไรข้างใน](git/1-internals.md) | รู้ว่าแต่ละคำสั่งขยับอะไร ไม่ต้องท่องจำ |
| [3.2 Branch, merge, rebase และทำงานเป็นทีม](git/2-branch-merge.md) | แก้ conflict โดยไม่เดา และส่ง PR ที่ดี |
| [3.3 กู้งานและแก้ปัญหา](git/3-recover.md) | กู้ commit ที่หาย หาตัวต้นเหตุ และรับมือเมื่อความลับหลุด |

งานที่ยังไม่เสร็จให้ merge เข้า `main` โดยซ่อนหลัง **feature flag** ไม่ใช่เก็บไว้ใน branch นาน ๆ และตั้ง branch protection ให้ต้องผ่าน CI กับ review ก่อน merge

## Python สำหรับงาน DevOps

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

**ทำให้พัง:** ลบ `timeout` ออกจากโค้ดที่เรียก API แล้วให้ปลายทางค้าง ดูว่าโปรแกรมของเราเป็นอย่างไร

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
