# 4.1 รัน container

**จบตอนนี้ทำได้:** เปิด ปิด ตรวจดู และลบ container ได้อย่างมั่นใจ

## Image กับ container

**Image** คือแม่พิมพ์ อ่านได้อย่างเดียว ส่วน **container** คือของที่ทำออกมาจากแม่พิมพ์และกำลังทำงาน image เดียวสร้างได้หลาย container

จริง ๆ แล้ว container คือ **process ธรรมดาบน Linux** ที่ถูกกั้นด้วยสองอย่าง

- **namespace** กำหนดว่า process *เห็น* อะไร เช่น เห็นแค่ไฟล์และ network ของตัวเอง
- **cgroup** กำหนดว่า process *ใช้* CPU และ memory ได้เท่าไร

ต่างจาก **virtual machine (VM)** ที่จำลองทั้งเครื่องพร้อมระบบปฏิบัติการของตัวเอง

| | Container | VM |
|---|---|---|
| Kernel (แกนของระบบปฏิบัติการ) | ใช้ร่วมกับเครื่องแม่ | มีของตัวเอง |
| เวลาเปิด | มักไม่ถึงวินาที | มักหลายสิบวินาที |
| การแยกจากกัน | น้อยกว่า | มากกว่า |

บน Mac และ Windows Docker จะเปิด VM Linux เล็ก ๆ ไว้เบื้องหลัง เพราะ container แบบ Linux ต้องใช้ Linux kernel

## คำสั่งแรก

```bash
docker run --rm hello-world
```

Docker ทำ 4 อย่าง: หา image ในเครื่อง → ไม่มีจึงดึงจาก Docker Hub → สร้าง container → รันแล้วแสดงผล

- `run` สร้าง container ใหม่แล้วเปิด
- `--rm` ลบ container ทิ้งเมื่อจบ ถ้าไม่ใส่ ตัวที่จบแล้วจะค้างอยู่ในเครื่อง

## รัน web server จริง

```bash
docker run --detach --name web --publish 127.0.0.1:8080:80 nginx:alpine
```

| ส่วน | ความหมาย |
|---|---|
| `--detach` (`-d`) | ทำงานเบื้องหลัง คืน terminal ให้เรา |
| `--name web` | ตั้งชื่อ ไม่ตั้งก็ได้ แต่จะได้ชื่อสุ่ม |
| `--publish 127.0.0.1:8080:80` (`-p`) | ใครเข้า port 8080 ของเครื่องเรา ให้ส่งต่อไป port 80 ใน container |
| `nginx:alpine` | ชื่อ image `nginx` เวอร์ชัน (tag) `alpine` |

จำลำดับ port ว่า **นอก:ใน** แล้วเปิด <http://localhost:8080>

> **ระวัง:** ถ้าเขียนแค่ `-p 8080:80` Docker จะเปิดรับจาก **ทุก network** ไม่ใช่แค่เครื่องเรา และกฎนี้ **ข้าม firewall อย่าง UFW** ไปได้ ใส่ `127.0.0.1:` นำหน้าเมื่อใช้แค่ในเครื่อง ([Docker: port publishing](https://docs.docker.com/engine/network/port-publishing/), [Install on Ubuntu](https://docs.docker.com/engine/install/ubuntu/))

## คำสั่งที่ใช้ทุกวัน

```bash
docker ps                 # container ที่กำลังทำงาน
docker ps --all           # รวมตัวที่หยุดแล้ว
docker logs --follow web  # อ่าน log ต่อเนื่อง กด Ctrl+C เพื่อออก
docker exec -it web sh    # เปิด shell ข้างใน พิมพ์ exit เพื่อออก
docker inspect web        # รายละเอียดทั้งหมดเป็น JSON
docker stats              # CPU และ memory ที่ใช้อยู่
docker stop web           # ขอให้ปิดอย่างเรียบร้อย
docker start web          # เปิดตัวเดิมอีกครั้ง
docker rm web             # ลบ ต้องหยุดก่อน
```

`-it` ใน `exec` รวมสองตัวเลือก: `-i` ให้พิมพ์เข้าไปได้ และ `-t` ให้หน้าจอทำงานเหมือน terminal

**`run` กับ `exec` ต่างกัน:** `run` สร้าง container **ใหม่** ส่วน `exec` สั่งงานใน container **ที่เปิดอยู่แล้ว**

## วงจรชีวิต

```mermaid
stateDiagram-v2
  [*] --> Running: docker run
  Running --> Exited: process หลักจบ หรือ docker stop
  Exited --> Running: docker start
  Exited --> [*]: docker rm
```

**Container อยู่ได้เท่าที่ process หลักยังทำงาน** process นี้เรียกว่า PID 1 ถ้ามันจบ container ก็หยุด นี่คือสาเหตุที่ `docker run -d ubuntu` หยุดทันที เพราะไม่มีงานให้ทำ

**`docker stop` ทำสองจังหวะ:** ส่งสัญญาณ `SIGTERM` เพื่อขอให้ปิด รอ 10 วินาที ถ้ายังไม่ปิดจึงส่ง `SIGKILL` เพื่อบังคับ ถ้าหยุดแล้วต้องรอครบ 10 วินาทีทุกครั้ง แปลว่าแอปไม่ได้รับสัญญาณ (วิธีแก้อยู่ในตอน 4.2)

## ส่งค่าเข้าไปและจำกัดทรัพยากร

```bash
docker run --rm --env GREETING=สวัสดี alpine sh -c 'echo "$GREETING"'
docker run --rm --memory 256m --cpus 0.5 alpine echo ok
```

- `--env` (`-e`) ส่ง environment variable ใช้กับค่าที่ต่างกันในแต่ละที่ เช่น ที่อยู่ database
- `--memory` กำหนดเพดาน ถ้าเกินจะถูกสั่งปิด (OOM kill)
- `--cpus` ถ้าเกินจะทำงานช้าลง แต่ไม่ถูกปิด

## เก็บกวาด

```bash
docker system df          # ดูว่าอะไรกินที่
docker container prune    # ลบ container ที่หยุดแล้ว
docker image prune        # ลบ image ที่ไม่มีชื่อ
```

`docker system prune --volumes` ลบข้อมูลใน volume ที่ไม่ได้ใช้ด้วย **อย่ารันถ้ายังไม่แน่ใจว่าในนั้นมีอะไร**

## Lab

1. รัน `nginx:alpine` ตามตัวอย่าง แล้วหา request ของตัวเองใน `docker logs`
2. ใช้ `docker exec` เข้าไปแก้ `/usr/share/nginx/html/index.html` แล้ว refresh หน้าเว็บ
3. `docker rm --force web` แล้ว `docker run` ใหม่ สิ่งที่แก้ยังอยู่ไหม
4. เปิด nginx อีกตัวพร้อมกันที่ port 8081
5. **ทำให้พัง:** เปิดตัวที่สามที่ port 8080 ซ้ำ อ่าน error แล้วเขียนด้วยคำของตัวเองว่าแปลว่าอะไร

## เช็กความเข้าใจ

1. `-p 9000:80` ต้องเปิด browser ที่ port ไหน
2. ข้อ 3 ใน lab ทำไมผลเป็นแบบนั้น
3. `docker run` กับ `docker start` ต่างกันอย่างไร

<details><summary>เฉลย</summary>

1. 9000 เลขหน้าคือฝั่งเครื่องเรา
2. หายไป เพราะที่แก้อยู่ใน container ตัวเดิมซึ่งถูกลบแล้ว ตัวใหม่เริ่มจาก image ที่ไม่เคยเปลี่ยน วิธีเก็บข้อมูลอยู่ในตอน 4.3
3. `run` สร้างตัวใหม่จาก image ส่วน `start` เปิดตัวเดิมที่หยุดอยู่
</details>

[← ภาพรวมบท 4](../04-containers.md) · [ถัดไป: 4.2 สร้าง image →](2-build.md)
