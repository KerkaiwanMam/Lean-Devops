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

ภาพนี้คือ Docker เกือบทั้งหมด แต่ละตอนลงรายละเอียดทีละส่วน

## เนื้อหาในบทนี้

ทุกตอนเริ่มจากปัญหา อธิบายว่าทำไมเครื่องมือทำงานแบบนั้น แล้วจึงลงคำสั่งพร้อมผลลัพธ์จริง ท้ายตอนมีแบบฝึก คำถาม และเฉลย รวมทั้งบทราว 22–28 ชั่วโมง

**ส่วนที่ 1: ใช้งานเป็น** เรียนตามลำดับ

| ตอน | เรียนแล้วทำอะไรได้ |
|---|---|
| [4.1 Container ตัวแรก](docker/1-run.md) | เปิด หยุด เข้าไปดู อ่าน log และรู้ว่าอะไรหายเมื่อไร |
| [4.2 เขียน Dockerfile](docker/2-build.md) | เริ่มจากไฟล์ที่แย่ แล้วแก้ 5 ปัญหาจนใช้จริงได้ |
| [4.3 เก็บข้อมูลให้อยู่รอด](docker/3-data.md) | เปิด database ที่ข้อมูลไม่หาย แก้เรื่องสิทธิ์ สำรองและกู้ |
| [4.4 Network](docker/4-network.md) | ให้ container คุยกัน เปิดให้คนนอกเท่าที่ตั้งใจ |
| [4.5 Docker Compose](docker/5-compose.md) | เปิดทั้งระบบด้วยคำสั่งเดียว เข้าใจตัวแปรและลำดับการเปิด |

**ส่วนที่ 2: ใช้ในงานจริง**

| ตอน | เรียนแล้วทำอะไรได้ |
|---|---|
| [4.6 Dockerfile ขั้นสูง](docker/6-advanced-build.md) | cache mount, ความลับตอน build, หลายภาษา, หลาย CPU |
| [4.7 Registry และความปลอดภัย](docker/7-registry-security.md) | ตั้ง tag ที่ย้อนกลับได้ ถอดสิทธิ์ที่ไม่ใช้ |
| [4.8 ข้างใน Docker](docker/8-internals.md) | ชี้ namespace, cgroup, layer และ PID 1 จากของจริง |
| [4.9 แก้ปัญหา](docker/9-debug.md) | มีลำดับการตรวจที่ใช้ได้ทุกครั้ง อ่าน exit code เป็น |
| [4.10 Docker บนระบบจริง](docker/10-production.md) | log, restart, deploy, rollback และงานประจำ |

ฝึกซ่อม: [โจทย์ container พัง 6 ข้อ](../labs/docker/drills) พร้อมเฉลย

รีบใช้งาน? อ่าน 4.1 → 4.2 → 4.5 ก่อน แล้วกลับมาอ่านที่เหลือเมื่อเจอปัญหา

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
- [ ] ให้เพื่อนทำ container พังแบบใดก็ได้ใน[ตารางของตอน 4.9](docker/9-debug.md#10-ตารางอาการ) แล้วหาสาเหตุภายใน 10 นาที
- [ ] ซ่อม [drill](../labs/docker/drills) ครบ 6 ข้อ ข้อละไม่เกิน 10 นาที
- [ ] ทำให้แอปของตัวเองผ่าน [checklist ก่อนขึ้นจริง](docker/10-production.md#checklist-ก่อนขึ้นจริง)
- [ ] สำรอง volume ลบทิ้ง แล้วกู้กลับมาได้
- [ ] อธิบายให้คนนอกสาย IT ฟังว่า image กับ container ต่างกันอย่างไร

[← ก่อนหน้า: Git และ Python](03-git-python.md) · [เริ่มตอน 4.1 →](docker/1-run.md)
