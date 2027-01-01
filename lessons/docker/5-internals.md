# 4.5 ข้างใน Docker ทำงานอย่างไร

**จบตอนนี้ทำได้:** อธิบายได้ว่าเกิดอะไรขึ้นหลัง `docker run` และใช้ความเข้าใจนั้นเดาสาเหตุปัญหาได้ถูก

ตอนก่อนหน้าสอนให้ *ใช้* ตอนนี้เปิดฝากระโปรงดู ตัวอย่างทำบน Linux ถ้าใช้ Docker Desktop ให้ข้ามคำสั่งที่ระบุว่า "บนเครื่องแม่" เพราะ process อยู่ใน VM ที่ซ่อนไว้

## ใครทำอะไรหลัง `docker run`

```mermaid
flowchart LR
  A[docker CLI] -- API --> B[dockerd]
  B --> C[containerd]
  C --> D[containerd-shim]
  D --> E[runc]
  E -- สร้างแล้วจบไป --> F[process ของเรา]
  D -. เฝ้าดู .-> F
```

| ส่วน | หน้าที่ | เหมือนกับ |
|---|---|---|
| **docker CLI** | แปลงคำสั่งเป็น API request | พนักงานรับออเดอร์ |
| **dockerd** | จัดการ network, volume, build และ API | ผู้จัดการร้าน |
| **containerd** | ดึง image และดูแลวงจรชีวิต container | หัวหน้าครัว |
| **runc** | ขอให้ kernel สร้าง container แล้วจบ | คนจุดเตา |
| **shim** | อยู่เฝ้า container แต่ละตัว เก็บ exit code | คนเฝ้าหม้อ |

**เรื่องที่ตามมา**

- `Cannot connect to the Docker daemon` แปลว่า CLI ติดต่อ dockerd ไม่ได้ ปัญหาไม่ได้อยู่ที่ image
- Kubernetes ใช้ containerd โดยตรงได้ จึงไม่ต้องมี dockerd แต่ image ที่เรา build ใช้ได้เหมือนเดิม เพราะทำตามมาตรฐาน **OCI** เดียวกัน

ดูของจริงบนเครื่องแม่:

```bash
docker run -d --name demo-redis redis:8-alpine
pid=$(docker inspect -f '{{.State.Pid}}' demo-redis)
ps -o pid,ppid,args -p "$pid"                        # redis-server เห็นได้จากเครื่องแม่
ps -o pid,args -p "$(ps -o ppid= -p "$pid")"         # แม่ของมันคือ containerd-shim
docker exec demo-redis ps                            # ข้างใน redis-server คือ PID 1
```

process เดียวกัน แต่มีเลขสองเลข เลขจริงบนเครื่องแม่ กับเลข 1 ใน container นี่คือผลของ namespace

## Namespace: เห็นอะไรได้บ้าง

| Namespace | แยกอะไร | สังเกตได้จาก |
|---|---|---|
| `pid` | รายการ process | `ps` เห็นแค่ของตัวเอง |
| `mnt` | ระบบไฟล์ | `/` เป็นของ image |
| `net` | network, port, IP | แต่ละตัวใช้ port 80 ได้พร้อมกัน |
| `uts` | ชื่อเครื่อง | `hostname` เป็นรหัส container |
| `ipc` | memory ที่ใช้ร่วมระหว่าง process | |
| `user` | เลขผู้ใช้ | **ปกติ Docker ไม่แยกให้** |
| `cgroup` | มุมมองของ cgroup | |

แถว `user` สำคัญมาก ถ้าไม่ตั้งค่าเพิ่ม **root ใน container คือ root คนเดียวกับเครื่องแม่** แค่ถูกจำกัดสิทธิ์ไว้ จึงต้องใช้ `USER` และอย่า mount โฟลเดอร์ของระบบเข้าไป

ลองสร้าง "container" เองโดยไม่ใช้ Docker:

```bash
sudo unshare --fork --pid --mount-proc --uts sh -c 'hostname my-box; hostname; ps'
```

`ps` เห็นแค่ตัวเอง และชื่อเครื่องเปลี่ยนเฉพาะข้างใน Docker ทำสิ่งเดียวกันนี้ แล้วเพิ่ม image, network และข้อจำกัดเข้าไป

## Cgroup: ใช้ได้เท่าไร

```bash
docker run --rm --memory 64m --cpus 0.5 alpine \
  sh -c 'cat /sys/fs/cgroup/memory.max /sys/fs/cgroup/cpu.max'
```

ได้ `67108864` (64 MB เป็น byte) และ `50000 100000` แปลว่าใช้ CPU ได้ 50 ms ในทุก 100 ms ครบแล้วต้องหยุดรอรอบถัดไป เรียกว่า **CPU throttling** แอปจะช้าเป็นช่วง ๆ โดยไม่มี error

เครื่องเก่าที่ใช้ cgroup v1 จะไม่มีไฟล์สองตัวนี้ ตรวจด้วย `docker info --format '{{.CgroupVersion}}'`

| ตัวเลือก | เกินแล้วเป็นอย่างไร |
|---|---|
| `--memory` | process ถูกปิด exit 137 |
| `--cpus` | ช้าลง |
| `--pids-limit` | สร้าง process เพิ่มไม่ได้ กัน fork bomb |

ไม่ตั้งอะไรเลย container หนึ่งตัวใช้ได้ **ทั้งเครื่อง**

## Capability: สิทธิ์ของ root ที่ถูกหั่นเป็นชิ้น

Linux แบ่งอำนาจของ root เป็นชิ้นย่อยที่เรียกว่า **capability** Docker ให้มาแค่บางชิ้น root ใน container จึงทำได้น้อยกว่า root จริง

```bash
docker run --rm alpine hostname x                        # Operation not permitted
docker run --rm --cap-drop ALL alpine chown 1 /tmp       # Operation not permitted
```

วิธีที่ดีคือ **ถอดทั้งหมด แล้วเพิ่มเฉพาะที่ต้องใช้** image `nginx` ต้องใช้ 4 ชิ้นนี้ในการทดสอบ ถ้าขาดจะขึ้น `chown ... Operation not permitted`

```bash
docker run --rm --cap-drop ALL --cap-add CHOWN --cap-add SETUID \
  --cap-add SETGID --cap-add NET_BIND_SERVICE nginx:alpine nginx -t
```

`--privileged` คืนทุกชิ้นและเปิดอุปกรณ์ของเครื่องแม่ให้ด้วย จึงแทบไม่เหลือการกั้น

## Layer และ copy-on-write

image คือ layer ซ้อนกัน **อ่านได้อย่างเดียว** เมื่อเปิด container Docker วางแผ่นบาง ๆ ที่เขียนได้ไว้บนสุด

```text
┌────────────────────────┐
│ ชั้นเขียนได้ของ container │  ← หายเมื่อ docker rm
├────────────────────────┤
│ COPY app.py            │
│ RUN pip install        │  ← อ่านอย่างเดียว container ทุกตัวใช้ร่วมกัน
│ python:3.13-slim       │
└────────────────────────┘
```

- **อ่าน** มองทะลุจากบนลงล่าง เจอชั้นไหนก่อนใช้อันนั้น
- **แก้** คัดลอกไฟล์ขึ้นมาชั้นบนก่อน แล้วแก้ที่สำเนา เรียกว่า **copy-on-write**
- **ลบ** วางป้าย "ไม่มีไฟล์นี้" ไว้ชั้นบน ของเดิมยังอยู่ข้างล่าง

ดูสิ่งที่ container เปลี่ยนไป `A` คือเพิ่ม `C` คือเปลี่ยน `D` คือลบ

```bash
docker exec demo-redis sh -c 'echo hi > /tmp/a; rm /etc/motd'
docker diff demo-redis
```

ความเข้าใจนี้อธิบายได้หลายเรื่อง

| สงสัยว่า | เพราะ |
|---|---|
| เปิด 10 container ทำไมไม่กินที่ 10 เท่า | ใช้ layer ข้างล่างร่วมกัน |
| `RUN rm` แล้วทำไม image ไม่เล็กลง | แค่วางป้าย ของเดิมยังอยู่ |
| ทำไมต้อง `apt-get install` กับลบ cache ใน `RUN` **เดียวกัน** | ถ้าแยก cache จะค้างใน layer แรก |
| ทำไม database ควรอยู่ใน volume | volume ไม่ผ่านระบบ layer จึงเร็วกว่าและไม่หายไปกับ container |

Docker Engine 29 ขึ้นไปที่ติดตั้งใหม่เก็บ image ผ่าน containerd แทนระบบเดิมชื่อ `overlay2` หลักการเหมือนกัน แต่ขนาดที่ `docker images` แสดงจะมีสองช่อง คือพื้นที่ที่ใช้จริงบน disk กับขนาดตอนส่งผ่าน network ([Docker: storage drivers](https://docs.docker.com/engine/storage/drivers/select-storage-driver/))

## ใน image มีอะไร

```bash
docker save redis:8-alpine | tar -tf - | head
docker inspect redis:8-alpine --format '{{json .Config}}'
docker buildx imagetools inspect redis:8-alpine
```

1. **Layers** ไฟล์บีบอัดทีละชั้น
2. **Config** ค่าจาก `CMD`, `ENV`, `USER` และประวัติการ build นี่คือเหตุผลที่ความลับใน `ENV` อ่านได้เสมอ
3. **Manifest** รายการว่าประกอบด้วยอะไรบ้าง digest คำนวณจากตรงนี้
4. **Index** รายการ manifest ของแต่ละ CPU `docker pull` เลือกตัวที่ตรงกับเครื่องให้

## PID 1 พิเศษอย่างไร

1. **ไม่ปิดเองเมื่อได้ `SIGTERM`** ถ้าโปรแกรมไม่ได้เขียนรับไว้ kernel จะเมิน
2. **ต้องเก็บศพ process ลูก** ที่จบแล้ว ไม่เก็บจะค้างเป็น **zombie** กินเลข process ไปเรื่อย ๆ

`--init` ใส่โปรแกรมเล็ก ๆ มาเป็น PID 1 เพื่อทำสองหน้าที่นี้แทน ผลที่วัดได้:

| คำสั่ง | เวลาหยุด | exit code |
|---|---|---|
| `docker run alpine sleep 100` | 10.2 วินาที | 137 |
| `docker run --init alpine sleep 100` | 0.1 วินาที | 143 |

ใช้เมื่อแก้โปรแกรมเองไม่ได้ หรือโปรแกรมเปิด process ลูกจำนวนมาก ใน Compose เขียน `init: true`

## Lab

1. รันชุดคำสั่งใน "ดูของจริง" แล้วจับคู่ PID นอกกับใน
2. เปิด nginx สองตัวจาก image เดียวกัน แก้ไฟล์ในตัวหนึ่ง แล้วดู `docker diff` ของทั้งคู่
3. `docker run -d --name cpu --cpus 0.2 alpine sh -c 'while :; do :; done'` แล้วดู `docker stats` ค่า CPU ควรอยู่ราว 20%
4. **ทำให้พัง:** รัน `nginx:alpine` ด้วย `--cap-drop ALL` แล้วเพิ่ม capability ทีละตัวตาม error จนเปิดได้
5. **ทำให้พัง:** รัน `nginx:alpine` ด้วย `--read-only` แล้วแก้ด้วย `--tmpfs` เฉพาะโฟลเดอร์ที่จำเป็น

## เช็กความเข้าใจ

1. ทำไม container เปิดเร็วกว่า VM มาก
2. root ใน container อันตรายต่อเครื่องแม่เมื่อไร
3. แยก `RUN apt-get update` กับ `RUN apt-get install` เป็นสองบรรทัดมีปัญหาอะไร

<details><summary>เฉลย</summary>

1. ไม่ต้องเปิด kernel ใหม่ เป็นแค่การสร้าง process ที่มี namespace กับ cgroup
2. เมื่อ mount โฟลเดอร์ของเครื่องแม่หรือ `docker.sock` เข้าไป, ใช้ `--privileged` หรือมีช่องโหว่ใน kernel เพราะเป็น root คนเดียวกัน
3. `update` ถูก cache ไว้ วันหลังเพิ่ม package ใน `install` จะใช้รายการเก่าซึ่งอาจไม่มีไฟล์นั้นแล้ว ให้รวมเป็น `RUN` เดียว
</details>

[← 4.4](4-ship-debug.md) · [ถัดไป: 4.6 Dockerfile ขั้นสูง →](6-advanced-build.md)
