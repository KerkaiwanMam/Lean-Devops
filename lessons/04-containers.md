# บทที่ 4: Docker

**เป้าหมาย:** นำแอปหนึ่งตัวมาบรรจุ รัน ส่งต่อ และแก้ปัญหาด้วย Docker ได้เองโดยไม่ต้องลอกคำสั่ง

ศัพท์ทุกคำเปิดดูได้ที่ [พจนานุกรมศัพท์](../GLOSSARY.md#docker)

## Docker แก้ปัญหาอะไร

แอปต้องการ Python 3.13 กับ library อีกสี่ตัว เครื่องเรามีครบจึงรันได้ พอย้ายไป server ที่มี Python 3.10 กลับพัง ปัญหานี้คือ "เครื่องฉันรันได้นะ"

Docker แก้โดย **แพ็กแอปไปพร้อมทุกอย่างที่แอปต้องใช้** เครื่องปลายทางมีแค่ Docker ก็พอ

```mermaid
flowchart LR
  A[Dockerfile<br/>สูตร] -- docker build --> B[Image<br/>แม่พิมพ์]
  B -- docker push --> C[(Registry<br/>คลัง)]
  C -- docker pull --> D[Image<br/>บน server]
  D -- docker run --> E[Container<br/>ตัวที่ทำงาน]
```

ภาพนี้คือ Docker เกือบทั้งหมด แต่ละบทย่อยลงรายละเอียดทีละส่วน

## บทย่อย

ตอน 4.1–4.4 คือพื้นฐานที่ต้องใช้ ตอน 4.5–4.8 ลงลึกถึงกลไกและการใช้บนระบบจริง ตอนละประมาณ 1.5–3 ชั่วโมงรวม lab

| ตอน | เรียนแล้วทำอะไรได้ |
|---|---|
| [4.1 รัน container](docker/1-run.md) | เปิด ปิด เข้าไปดู อ่าน log และเก็บกวาด |
| [4.2 สร้าง image](docker/2-build.md) | เขียน Dockerfile ที่เร็ว เล็ก และเข้าใจทุกบรรทัด |
| [4.3 ข้อมูล, network และ Compose](docker/3-compose.md) | เปิดแอปพร้อม database ด้วยคำสั่งเดียว |
| [4.4 Registry, ความปลอดภัย และการแก้ปัญหา](docker/4-ship-debug.md) | ส่ง image ให้เครื่องอื่น และหาสาเหตุเมื่อพัง |
| [4.5 ข้างใน Docker ทำงานอย่างไร](docker/5-internals.md) | อธิบาย namespace, cgroup, layer และ PID 1 จากของจริง |
| [4.6 Dockerfile ขั้นสูง](docker/6-advanced-build.md) | เขียนให้ Go, Node, เว็บ static, cache mount และหลาย CPU |
| [4.7 Network และ storage เชิงลึก](docker/7-network-storage.md) | แยกวง network, แก้ปัญหาสิทธิ์ไฟล์, สำรองและกู้ volume |
| [4.8 Docker บนระบบจริง](docker/8-production.md) | จัดการ log, restart, แยก dev กับ prod, ความลับ |

ฝึกซ่อม: [โจทย์ container พัง 6 ข้อ](../labs/docker/drills) พร้อมเฉลย

## แอปที่ใช้ฝึก

อยู่ที่ [`labs/demo`](../labs/demo) เป็นแอปย่อ URL ที่ใช้ Redis เก็บข้อมูล ทุกไฟล์รันได้จริง ถ้าเขียนแอปเองไว้แล้วในบท 3 จะใช้ของตัวเองก็ได้

```bash
git clone https://github.com/KerkaiwanMam/Lean-Devops.git
cd Lean-Devops/labs/demo
docker compose up --build --detach --wait
./smoke-test.sh
```

ติดตั้ง Docker ตาม [คู่มือทางการ](https://docs.docker.com/get-started/get-docker/) Windows และ Mac ใช้ Docker Desktop ส่วน Linux ใช้ Docker Engine

## สอบจบบท

ทำโดยไม่เปิดบทเรียน ถ้าทำได้ครบแสดงว่าใช้งานเป็นแล้ว

- [ ] เขียน Dockerfile ให้แอปภาษาอื่นที่ไม่ใช่ Python ตั้งแต่ศูนย์
- [ ] แก้โค้ดหนึ่งบรรทัดแล้ว build ใหม่ โดยขั้นติดตั้ง dependency ขึ้น `CACHED`
- [ ] เปิดแอปกับ database ด้วย Compose ลบ container ทั้งหมด เปิดใหม่ แล้วข้อมูลยังอยู่
- [ ] ให้เพื่อนทำ container พังแบบใดก็ได้ในตารางของตอน 4.4 แล้วหาสาเหตุภายใน 10 นาที
- [ ] ซ่อม [drill](../labs/docker/drills) ครบ 6 ข้อ ข้อละไม่เกิน 10 นาที
- [ ] ทำให้แอปของตัวเองผ่าน [checklist ก่อนขึ้นจริง](docker/8-production.md#checklist-ก่อนขึ้นจริง)
- [ ] สำรอง volume ลบทิ้ง แล้วกู้กลับมาได้
- [ ] อธิบายให้คนนอกสาย IT ฟังว่า image กับ container ต่างกันอย่างไร

[← ก่อนหน้า: Git และ Python](03-git-python.md) · [เริ่มตอน 4.1 →](docker/1-run.md)
