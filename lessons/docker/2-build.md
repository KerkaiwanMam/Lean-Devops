# 4.2 สร้าง image

**จบตอนนี้ทำได้:** เขียน Dockerfile เอง อธิบายได้ทุกบรรทัด และทำให้ build เร็วกับ image เล็ก

## Dockerfile แรก

**Dockerfile** คือสูตร เขียนเป็นข้อความ ทำจากบนลงล่าง

```dockerfile
FROM python:3.13-slim
WORKDIR /app
COPY . .
RUN pip install -r requirements.txt
CMD python app.py
```

```bash
cd labs/demo
docker build --file Dockerfile.first --tag demo:first .
```

- `--file` ระบุชื่อไฟล์ ถ้าไม่ใส่จะใช้ `Dockerfile` ซึ่งในโฟลเดอร์นี้คือฉบับสมบูรณ์
- `--tag demo:first` ตั้งชื่อ `demo` เวอร์ชัน `first`
- `.` ท้ายคำสั่งคือ **build context** หมายถึงโฟลเดอร์ที่ Docker หยิบไฟล์ได้ ไฟล์นอกโฟลเดอร์นี้ `COPY` ไม่ได้

สูตรนี้ใช้ได้ แต่มีปัญหา 5 ข้อ เราจะแก้ทีละข้อจนได้ [ฉบับสมบูรณ์](../../labs/demo/Dockerfile)

## คำสั่งใน Dockerfile

| คำสั่ง | ทำอะไร | จำง่าย ๆ |
|---|---|---|
| `FROM` | เลือก image ตั้งต้น | แป้งสำเร็จรูป |
| `WORKDIR` | ตั้งโฟลเดอร์ทำงาน ถ้าไม่มีจะสร้างให้ | `cd` ที่จำไว้ตลอด |
| `COPY` | คัดลอกไฟล์จาก context เข้า image | วางวัตถุดิบ |
| `RUN` | รันคำสั่ง **ตอน build** | ขั้นตอนในครัว |
| `CMD` | คำสั่งที่รัน **ตอนเปิด container** | วิธีเสิร์ฟ |
| `ENTRYPOINT` | โปรแกรมหลักที่ตายตัว ให้ `CMD` เป็นตัวเลือกเสริม | ใช้เมื่อ image ทำหน้าที่เหมือนคำสั่งหนึ่ง |
| `ENV` | ตั้งตัวแปรที่อยู่ใน image และเห็นตอนรัน | โน้ตติดกล่อง |
| `ARG` | ตัวแปรที่ใช้ได้แค่ตอน build | โน้ตที่ใช้เฉพาะในครัว |
| `EXPOSE` | บันทึกว่าแอปใช้ port ไหน **ไม่ได้เปิด port ให้** | ป้ายบอก |
| `USER` | เปลี่ยนผู้ใช้ที่รันคำสั่งถัดไป | เปลี่ยนคนทำ |
| `HEALTHCHECK` | คำสั่งตรวจว่าแอปยังทำงานดี | พยาบาลเดินตรวจ |

คนมักสับสน `RUN` กับ `CMD`: **`RUN` เกิดครั้งเดียวตอนสร้าง ส่วน `CMD` เกิดทุกครั้งที่เปิด**

## ปัญหา 1: แก้โค้ดนิดเดียวต้องติดตั้งใหม่หมด

แต่ละขั้นสร้าง **layer** Docker จำผลไว้ใน **cache** ถ้าขั้นไหนเปลี่ยน ขั้นนั้น **และทุกขั้นหลังจากนั้น** ต้องทำใหม่

`COPY . .` อยู่ก่อน `pip install` แก้โค้ดหนึ่งตัวอักษรจึงต้องติดตั้ง library ใหม่ทั้งหมด ทางแก้คือ **เอาสิ่งที่เปลี่ยนน้อยไว้ข้างบน**

```dockerfile
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
```

ลอง build สองครั้งโดยแก้ `app.py` คั่นกลาง ขั้นติดตั้งจะขึ้น `CACHED`

## ปัญหา 2: ไฟล์ที่ไม่ควรไปถูกส่งไปด้วย

`COPY . .` เอา `.git`, `.env` ที่มีรหัสผ่าน และขยะอื่นเข้าไปหมด สร้างไฟล์ [`.dockerignore`](../../labs/demo/.dockerignore) เพื่อกันออก และ copy เฉพาะไฟล์ที่ใช้

## ปัญหา 3: image ใหญ่และมีเครื่องมือเกินจำเป็น

**Multi-stage build** แบ่งเป็นสองช่วง ช่วงแรกทำงานหนัก ช่วงหลังหยิบเฉพาะผล

```dockerfile
FROM python:3.13-slim AS build
WORKDIR /app
RUN python -m venv /venv
COPY requirements.txt .
RUN /venv/bin/pip install --no-cache-dir -r requirements.txt

FROM python:3.13-slim
WORKDIR /app
COPY --from=build /venv /venv
COPY app.py .
```

สิ่งที่อยู่ในช่วงแรกจะไม่ติดไป นอกจากที่ `COPY --from=build` ผลขึ้นกับภาษา ภาษาที่ต้อง compile เช่น Go หรือ Java จะเล็กลงมาก เพราะทิ้ง compiler ได้ทั้งตัว ส่วนแอป Python ตัวนี้ลดได้แค่ 216 → 214 MB ในการทดสอบ เพราะ `slim` เล็กอยู่แล้ว และไม่มี library ที่ต้อง compile ให้จำว่า **ต้องวัด ไม่ใช่เชื่อตามสูตร**

**เลือก base image:** `slim` ตัดของที่ไม่จำเป็นออก เหมาะเป็นค่าเริ่มต้น ส่วน `alpine` เล็กกว่า แต่ใช้ library พื้นฐานคนละตัว (musl) บาง package ของ Python อาจติดตั้งยากขึ้น

## ปัญหา 4: ปิดไม่เรียบร้อย

`CMD python app.py` เรียกว่า **shell form** Docker จะรันผ่าน `/bin/sh` แอปจึงไม่ใช่ PID 1 และไม่ได้รับ `SIGTERM` ทดสอบกับ Dockerfile แรกแล้ว `docker stop` ใช้เวลา 10 วินาทีเต็ม และจบด้วย exit code 137 ส่วนฉบับที่แก้แล้วปิดในไม่ถึงวินาทีและได้ 0 ให้ใช้ **exec form** ที่เป็นวงเล็บเหลี่ยมแทน ([Docker](https://docs.docker.com/reference/build-checks/json-args-recommended/))

```dockerfile
CMD ["/venv/bin/gunicorn", "--bind", "0.0.0.0:8080", "app:create_app()"]
```

- **gunicorn** คือ web server สำหรับใช้งานจริง ส่วน `python app.py` เปิด server สำหรับพัฒนาเท่านั้น
- `0.0.0.0` คือรับจากทุกทาง ถ้าใช้ `127.0.0.1` จะรับแค่จากใน container เอง คนนอกเข้าไม่ได้

## ปัญหา 5: รันเป็น root

ถ้าไม่ระบุ container จะรันเป็น **root** ถ้าแอปถูกเจาะ ผู้โจมตีจะมีสิทธิ์สูงโดยไม่จำเป็น

```dockerfile
USER 10001
```

ใช้ตัวเลขแทนชื่อ เพราะ Kubernetes ตรวจจากตัวเลขได้ว่าไม่ใช่ root

## ใส่เลขเวอร์ชันลงใน image

```dockerfile
ARG APP_VERSION=dev
ENV APP_VERSION=$APP_VERSION
```

```bash
docker build --build-arg APP_VERSION=1.0.0 --tag demo:1.0.0 .
```

แอปตอบค่านี้ที่ `/version` จึงตรวจได้เสมอว่าเครื่องไหนรันเวอร์ชันอะไร

## ห้ามใส่รหัสผ่านใน image

- `ARG` และ `ENV` ไม่ใช่ที่เก็บความลับ คนที่ได้ image ไปอ่านค่าออกมาได้
- `COPY` ไฟล์ลับเข้าไปแล้ว `RUN rm` ทิ้ง **ก็ยังดึงกลับได้** เพราะอยู่ใน layer ก่อนหน้า

ถ้าต้องใช้ตอน build ให้ใช้ **secret mount** ซึ่งเห็นแค่ในขั้นนั้นและไม่ติดไปกับ image ([Docker: build secrets](https://docs.docker.com/build/building/secrets/))

```dockerfile
RUN --mount=type=secret,id=token ./download.sh /run/secrets/token
```

```bash
docker build --secret id=token,src=./token.txt .
```

ถ้าต้องใช้ตอนรัน ให้ส่งเข้าไปตอนเปิด container

## ตรวจผลงาน

```bash
docker build --check .                 # ตรวจข้อผิดพลาดที่พบบ่อยใน Dockerfile
docker images demo                     # ดูขนาด
docker history demo:1.0.0              # แต่ละ layer มาจากไหน ใหญ่เท่าไร
docker run --rm demo:1.0.0 id          # ต้องไม่ใช่ uid=0
```

## Lab

1. บันทึก Dockerfile แรกเป็น `Dockerfile.first` แล้ว build ด้วย `docker build -f Dockerfile.first -t demo:first .` จดเวลาและขนาด
2. แก้ทีละปัญหาทั้ง 5 ข้อ จดเวลาและขนาดหลังแก้แต่ละข้อ
3. เทียบกับ [`labs/demo/Dockerfile`](../../labs/demo/Dockerfile) อธิบายทุกบรรทัดที่ต่างกัน
4. **ทำให้พัง:** สลับ `COPY requirements.txt` ไปไว้หลัง `RUN pip install` แล้วอ่าน error
5. **ทำให้พัง:** เปลี่ยน `0.0.0.0` เป็น `127.0.0.1` แล้วลองเปิดจาก browser

## เช็กความเข้าใจ

1. `RUN` กับ `CMD` ต่างกันอย่างไร
2. ทำไมต้อง copy `requirements.txt` แยกก่อน
3. `EXPOSE 8080` ทำให้เข้าจากนอก container ได้ไหม

<details><summary>เฉลย</summary>

1. `RUN` ทำตอน build และผลติดไปกับ image ส่วน `CMD` ทำตอนเปิด container
2. เพื่อให้ layer ของ dependency ใช้ cache ได้เมื่อแก้แค่โค้ด
3. ไม่ได้ เป็นแค่การบันทึก ต้องใช้ `-p` ตอนรัน
</details>

อ่านต่อ: [Building best practices](https://docs.docker.com/build/building/best-practices/) · [Dockerfile reference](https://docs.docker.com/reference/dockerfile/)

[← 4.1](1-run.md) · [ถัดไป: 4.3 ข้อมูล, network และ Compose →](3-compose.md)
