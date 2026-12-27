# บทที่ 4: Container

**เป้าหมาย:** สร้าง image ที่เล็ก ปลอดภัย และให้ผลเหมือนกันทุกเครื่อง

## 4.1 Container ไม่ใช่ VM

container คือ **process ธรรมดาบน Linux** ที่ถูกจำกัดด้วย kernel สองอย่าง:

- **namespace** จำกัดว่า *เห็น* อะไร เช่น process, network, filesystem
- **cgroup** จำกัดว่า *ใช้* ได้เท่าไร เช่น CPU, memory

ทุก container ใช้ kernel ร่วมกับเครื่องแม่ จึงเปิดเร็ว แต่แยกจากกันน้อยกว่า VM การไม่รันเป็น root จึงสำคัญ

## 4.2 Image, layer และ cache

- แต่ละคำสั่งที่เปลี่ยน filesystem สร้าง layer หนึ่งชั้น เมื่อชั้นหนึ่งเปลี่ยน ชั้นถัดไปต้องสร้างใหม่ทั้งหมด
- จึงควร copy ไฟล์ dependency **ก่อน** โค้ด เพราะโค้ดเปลี่ยนบ่อยกว่า
- secret ที่ copy เข้าไปแล้วลบในชั้นถัดไป **ยังดึงออกมาได้** ให้ใช้ build secret แทน

## 4.3 Dockerfile ที่ดี

```dockerfile
# ---- stage 1: ติดตั้ง dependency ----
FROM python:3.13-slim AS build
WORKDIR /app
RUN python -m venv /venv
COPY requirements.txt .
RUN /venv/bin/pip install --no-cache-dir -r requirements.txt

# ---- stage 2: image ที่ใช้จริง ----
FROM python:3.13-slim
WORKDIR /app
COPY --from=build /venv /venv
COPY app.py .
USER 10001
EXPOSE 8080
CMD ["/venv/bin/python", "app.py"]
```

| เทคนิค | เหตุผล |
|---|---|
| Multi-stage build | แยกเครื่องมือ build ออก image สุดท้ายจึงเล็กลง ([Docker](https://docs.docker.com/build/building/best-practices/)) |
| Pin เวอร์ชัน base image | tag เดิมอาจชี้ไปคนละ image ในอีก 3 เดือน ([Docker](https://docs.docker.com/build/building/best-practices/)) งานจริงให้ pin ถึง digest `@sha256:...` |
| `.dockerignore` | กัน `.git`, `.env`, `node_modules` ไม่ให้เข้า build |
| `USER` ที่ไม่ใช่ root | ลดความเสียหายเมื่อแอปถูกเจาะ ใช้เลข UID เพื่อให้ Kubernetes ตรวจ `runAsNonRoot` ได้ |
| `CMD` แบบ `[...]` | แอปรับ `SIGTERM` โดยตรง จึงปิดเรียบร้อย |

ตัวอย่างนี้ใช้ Flask development server เพื่อให้สั้น ใช้งานจริงให้เปลี่ยนเป็น server สำหรับ production เช่น gunicorn

## 4.4 Network, volume และ Compose

- container ใน network เดียวกันเรียกกันด้วย **ชื่อ service** เช่น `redis:6379` ไม่ใช่ `localhost`
- ข้อมูลใน container หายเมื่อ container ถูกลบ ข้อมูลที่ต้องเก็บให้ใช้ volume
- Docker Compose เหมาะกับการพัฒนาในเครื่องและระบบขนาดเล็กที่มีเครื่องเดียว

## Lab

1. สร้าง image ของแอป `demo` แล้วตรวจด้วย `docker exec <id> id` ว่าไม่ใช่ root
2. ย้ายข้อมูล `/links` จาก memory ไป Redis แล้วเปิดทั้งสองตัวด้วย Compose
3. ลบ container แล้วเปิดใหม่ ข้อมูลต้องยังอยู่
4. แก้โค้ด 1 บรรทัดแล้ว build ใหม่ ขั้นติดตั้ง dependency ต้องขึ้น `CACHED`
5. **ทำให้พัง:** จำกัด memory ด้วย `--memory 20m` แล้วดู exit code และ `docker inspect` ว่าบอกอะไร

**ผ่านเมื่อ** เครื่องอื่นที่มีแค่ Docker รันระบบได้ด้วย `docker compose up`

## เช็กความเข้าใจ

1. namespace กับ cgroup ต่างกันอย่างไร
2. ทำไม `COPY requirements.txt` ต้องมาก่อน `COPY app.py`
3. แอปใน container A เรียก `localhost:6379` แต่ต่อ Redis ใน container B ไม่ได้ เพราะอะไร

<details><summary>เฉลย</summary>

1. namespace จำกัดสิ่งที่มองเห็น cgroup จำกัดปริมาณทรัพยากรที่ใช้
2. เมื่อแก้แค่โค้ด Docker จะใช้ layer ของ dependency จาก cache ได้
3. `localhost` คือ container A เอง ต้องใช้ชื่อ service ของ Redis
</details>

## แหล่งเรียน

- [Docker: Get started](https://docs.docker.com/get-started/) และ [Building best practices](https://docs.docker.com/build/building/best-practices/)
- [Docker lab: Building Container Images](https://docs.docker.com/guides/lab-building-images/): มีเรื่อง layer cache, non-root และ build secret

[← ก่อนหน้า](03-git-python.md) · [ถัดไป: CI/CD →](05-cicd.md)
