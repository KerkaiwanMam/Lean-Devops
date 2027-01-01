# 4.1 Container ตัวแรก

**จบตอนนี้ทำได้:** เปิด หยุด เข้าไปดู อ่าน log และลบ container ได้ และอธิบายได้ว่าแต่ละคำสั่งทำอะไรอยู่ข้างหลัง

**เวลา:** ประมาณ 2–3 ชั่วโมงรวมแบบฝึก · **ต้องรู้ก่อน:** พิมพ์คำสั่งใน terminal ได้ ([บท 1](../01-linux.md))

ผลลัพธ์ทุกชุดในบทนี้คัดลอกมาจากการรันจริงบน Linux กับ Docker 29.10.2 ตัวเลข รหัส และเวลาบนเครื่องคุณจะต่างออกไป แต่รูปแบบเหมือนกัน

## 1. ปัญหาที่มีก่อน Docker

สมมติคุณเขียนเว็บด้วย Python บนเครื่องตัวเอง ใช้ Python 3.13 กับ library สี่ตัว ทุกอย่างทำงานดี วันหนึ่งต้องเอาไปขึ้น server ซึ่งมี Python 3.10 ที่ระบบปฏิบัติการใช้อยู่ คุณมีทางเลือกไม่กี่ทาง

1. **อัปเกรด Python บน server** เสี่ยงทำให้โปรแกรมอื่นที่พึ่ง 3.10 พัง
2. **ติดตั้งสองเวอร์ชันคู่กัน** ทำได้ แต่ต้องจำว่าแอปไหนใช้ตัวไหน และต้องทำซ้ำบน server ทุกเครื่อง
3. **เขียนคู่มือติดตั้ง 30 ขั้น** แล้วหวังว่าทุกคนทำตามครบและได้ผลเหมือนกัน

ทั้งสามทางมีรากเดียวกัน คือ **แอปกับสิ่งที่แอปต้องพึ่งอยู่แยกกัน** โค้ดเดินทางไป server แต่ Python, library และไฟล์ระบบไม่ได้ตามไปด้วย จึงเกิดประโยคคลาสสิก "เครื่องฉันรันได้นะ"

ทางแก้ยุคก่อนคือ **virtual machine (VM)** ยกไปทั้งเครื่องเลย ปัญหาหายจริง แต่แต่ละ VM มีระบบปฏิบัติการเต็มชุดของตัวเอง มักมีขนาดหลาย GB และต้องรอ boot เหมือนเปิดเครื่องใหม่ ถ้ามีแอป 20 ตัว ก็ต้องดูแลระบบปฏิบัติการ 20 ชุด

Docker เลือกทางกลาง **แพ็กแอปกับไฟล์ทุกไฟล์ที่แอปต้องใช้ แต่ไม่แพ็ก kernel** ทุก container บนเครื่องใช้ kernel ตัวเดียวกับเครื่องแม่

> **Kernel** คือแกนของระบบปฏิบัติการ คอยคุยกับ CPU, memory, disk และ network แทนโปรแกรมทั้งหมด ส่วนคำสั่งอย่าง `ls` หรือ library ของภาษาเป็นแค่ไฟล์ที่วางอยู่ข้างบน

```mermaid
flowchart TB
  subgraph vm[แบบ VM]
    direction TB
    a1[แอป A + library] --> o1[ระบบปฏิบัติการเต็มชุด + kernel]
    a2[แอป B + library] --> o2[ระบบปฏิบัติการเต็มชุด + kernel]
    o1 --> h1[Hypervisor]
    o2 --> h1
    h1 --> m1[เครื่องจริง]
  end
  subgraph ct[แบบ container]
    direction TB
    b1[แอป A + library] --> k[kernel ตัวเดียวของเครื่องแม่]
    b2[แอป B + library] --> k
    k --> m2[เครื่องจริง]
  end
```

### พิสูจน์ว่า kernel เป็นตัวเดียวกัน

คำพูดข้างบนตรวจได้ด้วยสี่คำสั่ง (ถ้ายังไม่ได้ติดตั้ง Docker ข้ามไปหัวข้อ 2 ก่อนแล้วค่อยกลับมา)

```console
$ grep PRETTY /etc/os-release
PRETTY_NAME="Ubuntu 24.04.5 LTS"
$ docker run --rm alpine cat /etc/os-release | head -3
NAME="Alpine Linux"
ID=alpine
VERSION_ID=3.25.1
```

เครื่องแม่เป็น Ubuntu แต่ข้างใน container เป็น Alpine ซึ่งเป็น Linux อีกตระกูลหนึ่ง ดูเหมือนคนละเครื่องโดยสิ้นเชิง ทีนี้ถามหา kernel

```console
$ uname -r
6.18.44-fc-v5796
$ docker run --rm alpine uname -r
6.18.44-fc-v5796
```

ตรงกันทุกตัวอักษร "Alpine" ที่เห็นเป็นแค่**ชุดไฟล์**ของ Alpine ที่วางบน kernel ของ Ubuntu ข้อเท็จจริงนี้อธิบายได้อีกหลายเรื่อง

- **ทำไม container เปิดเร็ว** ไม่มี kernel ให้ boot เป็นแค่การเปิดโปรแกรมหนึ่งตัวในกล่องที่กั้นไว้
- **ทำไม container ของ Linux รันบน Windows หรือ Mac ตรง ๆ ไม่ได้** เพราะไม่มี kernel ของ Linux ให้ใช้ Docker Desktop จึงแอบเปิด VM ของ Linux ตัวเล็กไว้ให้
- **ทำไม container กั้นได้ไม่แน่นเท่า VM** ถ้า kernel มีช่องโหว่ ทุก container บนเครื่องเสี่ยงพร้อมกัน

| | VM | Container |
|---|---|---|
| แยกจากกันด้วย | ฮาร์ดแวร์จำลอง | ความสามารถของ kernel |
| ในกล่องมี | ระบบปฏิบัติการเต็มชุด | แอปกับไฟล์ที่แอปใช้ |
| เริ่มทำงาน | รอ boot | เท่ากับเปิดโปรแกรม |
| เหมาะกับ | ต้องการ kernel คนละตัว หรือกั้นคนที่ไม่ไว้ใจกัน | แพ็กและส่งมอบแอป |

ในงานจริงใช้คู่กันเป็นปกติ เช่น เช่า EC2 (ซึ่งเป็น VM) แล้วรัน container หลายตัวข้างใน

## 2. ติดตั้ง

| ระบบ | ใช้อะไร |
|---|---|
| Windows, macOS | [Docker Desktop](https://docs.docker.com/get-started/get-docker/) |
| Linux | [Docker Engine](https://docs.docker.com/engine/install/) จาก repository ของ Docker |

บน Linux ให้ติดตั้งตามหน้าของ distribution ที่ใช้ และระวังว่า package ชื่อ `docker.io` หรือ `podman-docker` ที่มากับ distribution **ไม่ใช่ของ Docker เอง** คู่มือทางการให้ถอนออกก่อน เพราะอาจชนกัน ([Ubuntu](https://docs.docker.com/engine/install/ubuntu/))

หลังติดตั้งบน Linux จะพบว่าต้องพิมพ์ `sudo` ทุกครั้ง แก้โดยเพิ่มตัวเองเข้ากลุ่ม `docker`

```bash
sudo usermod -aG docker $USER
```

แล้ว **logout และ login ใหม่** เพราะ Linux อ่านรายชื่อกลุ่มตอน login เท่านั้น

> **รู้ไว้ก่อนทำ:** คนที่อยู่ในกลุ่ม `docker` มีสิทธิ์เทียบเท่า root ของเครื่อง เพราะสั่งให้ Docker เปิดโฟลเดอร์ใดก็ได้ของเครื่องแม่เข้าไปใน container ([คำเตือนทางการ](https://docs.docker.com/engine/install/linux-postinstall/)) บนเครื่องตัวเองไม่เป็นไร บน server ที่ใช้ร่วมกันต้องคิดก่อน เราจะพิสูจน์เรื่องนี้ใน[ตอน 4.7](7-registry-security.md)

ตรวจว่าใช้ได้

```console
$ docker version
Client: Docker Engine - Community
 Version:           29.10.2
 ...
Server: Docker Engine - Community
 Engine:
  Version:          29.10.2
 ...
```

สังเกตว่ามี **สองส่วน** คือ Client กับ Server นี่คือเรื่องแรกที่ต้องเข้าใจเกี่ยวกับ Docker

- **Client** คือคำสั่ง `docker` ที่เราพิมพ์ มันไม่ได้สร้าง container เอง แค่ส่งคำขอ
- **Server** หรือ **daemon** (ชื่อโปรแกรม `dockerd`) ทำงานอยู่เบื้องหลัง เป็นคนทำงานจริงทั้งหมด

ถ้าเห็นเฉพาะ Client แล้วตามด้วย `Cannot connect to the Docker daemon` แปลว่าเราพิมพ์ถูกแล้ว แต่ **ไม่มีคนรับคำขอ** บน Linux ให้ลอง `sudo systemctl start docker` บน Windows หรือ Mac ให้เปิดโปรแกรม Docker Desktop ถ้าขึ้น `permission denied` แทน แปลว่า daemon ทำงานอยู่ แต่เรายังไม่มีสิทธิ์ ให้กลับไปดูเรื่องกลุ่ม `docker`

## 3. Hello world ทีละบรรทัด

```console
$ docker run --rm hello-world
Unable to find image 'hello-world:latest' locally
latest: Pulling from library/hello-world
4f55086f7dd0: Pulling fs layer
4f55086f7dd0: Pull complete
Digest: sha256:8c1bdbe92e92a6c632bd8ece95b3547a40c7607df1e44fd91f649a030a4abdd1
Status: Downloaded newer image for hello-world:latest

Hello from Docker!
This message shows that your installation appears to be working correctly.
...
```

คำสั่งสั้น ๆ บรรทัดเดียวทำงานหลายอย่าง อ่านทีละบรรทัด

| บรรทัด | เกิดอะไรขึ้น |
|---|---|
| `Unable to find image ... locally` | ไม่ใช่ error แค่บอกว่าเครื่องนี้ยังไม่มี image จะไปโหลดให้ |
| `hello-world:latest` | เราไม่ได้ใส่ tag Docker จึงเติม `latest` ให้เอง |
| `Pulling from library/hello-world` | ไปที่ Docker Hub กลุ่ม `library` คือ image ที่ Docker ดูแลร่วมกับเจ้าของโครงการ |
| `4f55086f7dd0: Pull complete` | โหลดเสร็จทีละ **layer** ตัวนี้มีแค่ชั้นเดียว image ใหญ่จะมีหลายบรรทัด |
| `Digest: sha256:...` | ลายนิ้วมือของเนื้อหา ใช้ยืนยันว่าได้ของชิ้นไหน |
| `Hello from Docker!` | โปรแกรมข้างใน container พิมพ์ออกมา แล้วจบการทำงาน |

ตรงนี้มีคำศัพท์สองคำที่ใช้ไปตลอดทั้งบท

- **Image** คือแม่พิมพ์ เป็นชุดไฟล์กับค่าตั้งต้นที่ **อ่านได้อย่างเดียว** เก็บอยู่เฉย ๆ บน disk ไม่ได้ทำงาน
- **Container** คือสิ่งที่เกิดเมื่อนำ image มาเปิดทำงาน image หนึ่งตัวเปิดได้หลาย container และแต่ละตัวไม่เกี่ยวกัน

ถ้าเคยเขียนโปรแกรม image คล้าย class ส่วน container คล้าย object

`docker run` จึงเป็นสามคำสั่งรวมกัน คือ `docker pull` (โหลดถ้ายังไม่มี), `docker create` (สร้าง container) และ `docker start` (เปิด)

## 4. Container อยู่ได้เท่าที่โปรแกรมหลักยังทำงาน

ความเข้าใจผิดอันดับหนึ่งของมือใหม่คือคิดว่า container เป็นเครื่องเล็ก ๆ ที่เปิดทิ้งไว้ได้ ลองดู

```console
$ docker run -d --name demo1 alpine
c8430e96311be98780e90f9c6d96bc9b4f28e755432dac38fb513ab1fb8e22c5
$ docker ps -a --filter name=demo1
CONTAINER ID   IMAGE     COMMAND     CREATED        STATUS                    PORTS     NAMES
c8430e96311b   alpine    "/bin/sh"   1 second ago   Exited (0) 1 second ago             demo1
```

สั่งเปิดแล้ว แต่หนึ่งวินาทีต่อมาปิดไปแล้ว และรหัสจบเป็น `0` ซึ่งแปลว่า **ปกติดี** ไม่ได้พัง

เหตุผลอยู่ในช่อง `COMMAND` image `alpine` สั่งให้เปิด `/bin/sh` เมื่อไม่มีใครพิมพ์อะไรให้ shell ก็จบ และ **เมื่อโปรแกรมหลักจบ container ก็จบ** ไม่มีอะไรเหลือให้ทำงานต่อ

ดังนั้นคำถามว่า "ทำไม container ปิดเอง" มักต้องเปลี่ยนเป็น "ทำไมโปรแกรมหลักของมันจบ" ทำให้ alpine อยู่นานขึ้นได้ด้วยการสั่งให้ทำงานที่ใช้เวลา

```bash
docker rm demo1
docker run -d --name demo1 alpine sleep 1000
docker rm -f demo1
```

คำที่พิมพ์ต่อท้ายชื่อ image คือ **คำสั่งที่จะใช้แทนค่าเริ่มต้น** ดูในกล่องจากมุมของมันเอง

```console
$ docker run --rm alpine ps
PID   USER     TIME  COMMAND
    1 root      0:00 ps
```

มีโปรแกรมตัวเดียวในโลกของมัน และได้หมายเลข (PID) 1 บน Linux ปกติ PID 1 คือโปรแกรมแรกที่เปิดหลัง boot เรื่องนี้จะกลับมาสำคัญตอนเราสั่งหยุด

## 5. เปิดเว็บ server จริง

```console
$ docker run -d --name web -p 127.0.0.1:8080:80 nginx:alpine
db1fdae2e9735aad3cbdb739fd18950a6b946381ab4257a29f5db164c430e196
```

เปิด <http://127.0.0.1:8080> ใน browser จะเห็นหน้า "Welcome to nginx!" แยกคำสั่งทีละชิ้น

| ชิ้น | ความหมาย | ถ้าไม่ใส่ |
|---|---|---|
| `docker run` | สร้าง container ใหม่แล้วเปิด | |
| `-d` | **detached** ทำงานเบื้องหลัง คืน terminal ให้เรา | terminal ค้างแสดง log กด Ctrl+C จะหยุด container |
| `--name web` | ตั้งชื่อ ต้องยาวอย่างน้อย 2 ตัวอักษร | Docker สุ่มชื่อให้ เช่น `charming_poitras` |
| `-p 127.0.0.1:8080:80` | ต่อ port ของเครื่องเราเข้า container | เข้าจาก browser ไม่ได้ |
| `nginx:alpine` | image ชื่อ `nginx` tag `alpine` | |

บรรทัดยาวที่ได้กลับมาคือรหัสเต็มของ container ใช้แค่ไม่กี่ตัวแรกแทนชื่อได้ เช่น `docker stop db1f`

### `-p` อ่านอย่างไร

```text
-p 127.0.0.1:8080:80
   └───┬───┘ └┬─┘ └┬┘
  รับจากไหน  port   port ที่แอปฟัง
            เครื่องเรา  อยู่ข้างใน
```

nginx ข้างในฟังที่ port 80 เสมอ แต่ network ของ container แยกจากเครื่องเรา ต้องเปิดประตูเชื่อมให้ **เลขหน้าคือฝั่งเรา เลขหลังคือฝั่ง container** จำว่าเดินจากนอกเข้าใน

ส่วน `127.0.0.1` สำคัญกว่าที่คิด ถ้าเขียนแค่ `-p 8080:80` Docker จะรับจาก **ทุก address** ของเครื่อง ใครที่อยู่ network เดียวกัน หรืออินเทอร์เน็ตถ้าเป็น server ก็เข้าได้ เอกสารทางการเขียนตรง ๆ ว่าการ publish port ไม่ปลอดภัยโดยค่าเริ่มต้น ([port publishing](https://docs.docker.com/engine/network/port-publishing/)) ทั้งบทนี้จึงใส่ `127.0.0.1` ทุกครั้ง แนะนำให้ติดเป็นนิสัย

## 6. ดูว่าอะไรกำลังเกิดขึ้น

### `docker ps`

```console
$ docker ps
CONTAINER ID   IMAGE          COMMAND                  CREATED         STATUS        PORTS                    NAMES
db1fdae2e973   nginx:alpine   "/docker-entrypoint.…"   2 seconds ago   Up 1 second   127.0.0.1:8080->80/tcp   web
```

ช่องที่ต้องมองก่อนคือ `STATUS` และ `PORTS`

- `Up 1 second` ทำงานอยู่ ถ้าเปิดมาทั้งวันแต่ขึ้นแค่ไม่กี่วินาที แปลว่ามันเพิ่งเปิดใหม่ อาจกำลังพังวน
- `127.0.0.1:8080->80/tcp` ประตูเปิดอยู่ ถ้าเห็นแค่ `80/tcp` ไม่มีลูกศร แปลว่า **ยังไม่ได้ publish**

`docker ps` แสดงเฉพาะตัวที่ทำงานอยู่ ใส่ `-a` เพื่อดูตัวที่ปิดแล้วด้วย ถ้าเปิดแล้ว "หาย" ให้ใช้ `-a` เสมอ

### `docker logs`

ลองเรียกหน้าที่มีกับหน้าที่ไม่มี แล้วดู log

```console
$ curl -sI http://127.0.0.1:8080 | head -2
HTTP/1.1 200 OK
Server: nginx/1.31.11
$ curl -s http://127.0.0.1:8080/nope > /dev/null
$ docker logs --tail 3 web
172.17.0.1 - - [01/Jan/2027:11:35:10 +0000] "HEAD / HTTP/1.1" 200 0 "-" "curl/8.5.0" "-"
2027/01/01 11:35:10 [error] 21#21: *2 open() "/usr/share/nginx/html/nope" failed (2: No such file or directory), ...
172.17.0.1 - - [01/Jan/2027:11:35:10 +0000] "GET /nope HTTP/1.1" 404 154 "-" "curl/8.5.0" "-"
```

Docker ไม่ได้ไปหาไฟล์ log ของแอป มันเก็บ **ทุกอย่างที่โปรแกรมหลักพิมพ์ออกหน้าจอ** ซึ่งมีสองช่องทาง

- **stdout** ข้อความปกติ
- **stderr** ข้อความผิดพลาด

จึงเป็นธรรมเนียมว่าแอปใน container ต้องพิมพ์ log ออกหน้าจอ ไม่ใช่เขียนลงไฟล์ ถ้าเขียนลงไฟล์ `docker logs` จะว่างเปล่า

| ตัวเลือก | ใช้เมื่อ |
|---|---|
| `-f` | ดูสดต่อเนื่อง กด Ctrl+C เพื่อเลิกดู (ไม่ได้หยุด container) |
| `--tail 50` | เอาแค่ 50 บรรทัดท้าย |
| `--since 10m` | ย้อนหลัง 10 นาที |
| `-t` | ใส่เวลาหน้าทุกบรรทัด |

> **กับดัก:** `docker logs web | grep error` อาจกรองไม่ได้ผล เพราะ `|` ส่งต่อเฉพาะ stdout ส่วน stderr พุ่งขึ้นจอตรง ๆ ต้องรวมสองทางก่อน: `docker logs web 2>&1 | grep error`

> **กับดักของ Python:** แอปทำงานแต่ log ว่าง เพราะ Python พักข้อความไว้ใน buffer เมื่อไม่ได้ต่อกับจอ ทดสอบแล้ว `print("hello")` ตามด้วยการรอ ได้ log ว่างเปล่า พอใส่ `-e PYTHONUNBUFFERED=1` ข้อความขึ้นทันที

### `docker exec`: เข้าไปข้างใน

```console
$ docker exec web ps
PID   USER     TIME  COMMAND
    1 root      0:00 nginx: master process nginx -g daemon off;
   20 nginx     0:00 nginx: worker process
   21 nginx     0:00 nginx: worker process
   ...
   24 root      0:00 ps
```

`exec` เปิดโปรแกรม **เพิ่ม** ใน container ที่ทำงานอยู่ จะเห็น `ps` ของเราเป็นโปรแกรมอีกตัวข้าง ๆ nginx ถ้าอยากพิมพ์โต้ตอบได้ต้องใส่ `-it`

```bash
docker exec -it web sh
```

- `-i` (interactive) ต่อคีย์บอร์ดของเราเข้าไป
- `-t` (tty) ทำให้เหมือนหน้าจอ terminal จริง มี prompt และสี

ไม่ใส่ `-i` แล้วข้อมูลที่ส่งเข้าไปจะหายเงียบ ๆ ดูผลจริง

```console
$ echo hi | docker run --rm alpine cat
$ echo hi | docker run --rm -i alpine cat
hi
```

บรรทัดแรกไม่มี error และไม่มีอะไรออกมา เจอแบบนี้ใน script จะหาสาเหตุนานมากถ้าไม่เคยรู้

ออกจาก shell ด้วย `exit` container ไม่หยุด เพราะ shell นี้ไม่ใช่โปรแกรมหลัก

| | `docker run` | `docker exec` |
|---|---|---|
| ทำกับ | image | container ที่ทำงานอยู่ |
| ได้ | container ใหม่ | โปรแกรมเพิ่มในตัวเดิม |
| โปรแกรมจบแล้ว | container จบ | container อยู่ต่อ |

### `docker stats` และ `docker inspect`

```console
$ docker stats --no-stream web
CONTAINER ID   NAME      CPU %     MEM USAGE / LIMIT     MEM %     NET I/O           BLOCK I/O   PIDS
db1fdae2e973   web       0.00%     6.637MiB / 15.71GiB   0.04%     1.01kB / 1.26kB   0B / 0B     5
```

ดู `LIMIT` ให้ดี `15.71GiB` คือ memory **ทั้งเครื่อง** แปลว่า container นี้ไม่มีเพดานเลย จะกลับมาเรื่องนี้ในหัวข้อ 9

`docker inspect web` พิมพ์ข้อมูลทุกอย่างเป็น JSON ยาวหลายร้อยบรรทัด มักดึงเฉพาะที่ต้องการ

```console
$ docker inspect web -f '{{.State.Status}} {{.NetworkSettings.Networks.bridge.IPAddress}} {{.Config.Image}}'
running 172.17.0.2 nginx:alpine
```

## 7. แก้ไฟล์ข้างใน แล้วอะไรหายเมื่อไร

หัวข้อนี้สั้นแต่สำคัญที่สุดของตอน ทำตามทีละบรรทัด

```console
$ docker exec web sh -c 'echo changed > /usr/share/nginx/html/index.html'
$ curl -s http://127.0.0.1:8080
changed
```

แก้หน้าเว็บสำเร็จ ลองหยุดแล้วเปิดใหม่

```console
$ docker stop web
web
$ docker start web
web
$ curl -s http://127.0.0.1:8080
changed
```

ยังอยู่ ทีนี้ **ลบ** แล้วสร้างใหม่จาก image เดิม

```console
$ docker rm -f web
web
$ docker run -d --name web -p 127.0.0.1:8080:80 nginx:alpine
$ curl -s http://127.0.0.1:8080 | head -4
<!DOCTYPE html>
<html>
<head>
<title>Welcome to nginx!</title>
```

สิ่งที่แก้ไว้หายหมด อธิบายได้ดังนี้ image อ่านได้อย่างเดียว เมื่อสร้าง container Docker วาง **ชั้นเขียนได้** บาง ๆ ไว้บนสุด ไฟล์ที่เราแก้อยู่ในชั้นนั้น ชั้นนี้ผูกกับ container ตัวเดียว

- `stop` กับ `start` ใช้ container **ตัวเดิม** ชั้นเขียนได้ยังอยู่
- `rm` ทิ้งชั้นนั้นไปพร้อม container
- `run` ใหม่ได้ container **คนละตัว** เริ่มจากชั้นว่าง

ดูได้ว่าชั้นเขียนได้มีอะไรบ้าง

```console
$ docker diff web
C /usr/share/nginx/html/index.html
A /var/cache/nginx/client_temp
A /run/nginx.pid
```

`C` คือเปลี่ยน `A` คือเพิ่ม `D` คือลบ (ตัดมาเฉพาะบางบรรทัด)

**ผลที่ตามมาในงานจริงมีสองข้อ**

1. **อย่าแก้ปัญหาด้วยการเข้าไปแก้ใน container** มันหายในการ deploy ครั้งถัดไป และไม่มีใครรู้ว่าเคยแก้ ต้องแก้ที่ Dockerfile แล้วสร้างใหม่ ([ตอน 4.2](2-build.md)) Docker แนะนำให้ออกแบบ container ให้ **ทิ้งได้เสมอ** ([best practices](https://docs.docker.com/build/building/best-practices/))
2. **ข้อมูลที่ต้องอยู่ต่อ เช่น database ห้ามอยู่ในชั้นนี้** ต้องเก็บใน volume ([ตอน 4.3](3-data.md))

## 8. หยุดอย่างถูกวิธี

`docker stop` ไม่ได้ปิดทันที มันทำสองจังหวะ

1. ส่งสัญญาณ **SIGTERM** ไปที่ PID 1 แปลว่า "ขอให้เก็บงานแล้วปิดตัว"
2. รอ 10 วินาที ถ้ายังไม่จบ ส่ง **SIGKILL** ซึ่ง kernel ปิดให้ทันที โปรแกรมไม่มีโอกาสทำอะไร

```console
$ time docker stop web
web
real	0m0.269s
$ docker ps -a --filter name=web --format '{{.Names}} {{.Status}}'
web Exited (0) Less than a second ago
```

nginx รับ SIGTERM แล้วปิดตัวเรียบร้อย ใช้ 0.27 วินาที จบด้วย 0 เทียบกับ `sleep`

```console
$ docker run -d --name slow alpine sleep 1000
$ time docker stop slow
slow
real	0m10.139s
$ docker inspect slow -f '{{.State.ExitCode}}'
137
```

ใช้ครบ 10 วินาทีและจบด้วย 137 เพราะ `sleep` เป็น PID 1 ที่ไม่ได้เขียนรับ SIGTERM ไว้ kernel จะ **ไม่ใช้พฤติกรรมเริ่มต้นกับ PID 1** สัญญาณจึงถูกเมิน (กลไกเต็มอยู่ใน[ตอน 4.8](8-internals.md))

ทำไมต้องสนใจ 10 วินาทีนี้ ทุกครั้งที่ deploy แอปต้องปิดตัวเก่า ถ้าแอปไม่รับ SIGTERM จะช้าทุกครั้ง และ request ที่ทำค้างอยู่ถูกตัดกลางคันทุกครั้ง

**Exit code 137 มาจากไหน:** โปรแกรมที่ถูกสัญญาณปิดจะได้รหัส `128 + เลขสัญญาณ` SIGKILL คือ 9 จึงได้ 137 ส่วน SIGTERM คือ 15 ได้ 143

| คำสั่ง | ใช้เมื่อ |
|---|---|
| `docker stop web` | ปกติ |
| `docker stop -t 30 web` | แอปต้องใช้เวลาเก็บงานนานกว่า 10 วินาที |
| `docker kill web` | ค้าง ไม่ตอบสนอง |
| `docker restart web` | หยุดแล้วเปิดตัวเดิม **ไม่ได้ใช้ image หรือค่าตั้งใหม่** |

## 9. ส่งค่าตั้งและจำกัดทรัพยากร

### ตัวแปรสภาพแวดล้อม

image เดียวกันควรใช้ได้ทั้งเครื่องเราและระบบจริง สิ่งที่ต่างกัน เช่น ที่อยู่ database ส่งเข้าไปตอนเปิด

```console
$ docker run --rm -e GREETING=hi alpine env
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
HOSTNAME=5d10971c3b43
GREETING=hi
HOME=/root
```

container ไม่ได้รับตัวแปรจากเครื่องเราโดยอัตโนมัติ เห็นเฉพาะที่ส่งให้ ถ้ามีหลายตัวให้เก็บในไฟล์แล้วใช้ `--env-file app.env`

ค่าใน `-e` กำหนดตอน **สร้าง** container เปลี่ยนทีหลังไม่ได้ ต้องลบแล้วสร้างใหม่ ซึ่งไม่เป็นไร เพราะ container ถูกออกแบบมาให้ทิ้งได้

### Memory และ CPU

ไม่ตั้งอะไรเลย container หนึ่งตัวใช้ได้ทั้งเครื่อง แอปที่ memory รั่วตัวเดียวจึงทำให้ทุกอย่างบนเครื่องล่มตามได้ ([resource constraints](https://docs.docker.com/engine/containers/resource_constraints/)) ลองให้โปรแกรมขอ 200 MB ในกล่อง 50 MB

```console
$ docker run --name oom --memory 50m --memory-swap 50m python:3.13-slim \
    python -c "b=bytearray(200*1024*1024); print('ok')"
$ echo $?
137
$ docker inspect oom -f 'exit={{.State.ExitCode}} oom={{.State.OOMKilled}}'
exit=137 oom=true
$ docker rm oom
```

**ไม่มีข้อความ error เลย** โปรแกรมหายไปเฉย ๆ เพราะ kernel ปิดมันโดยไม่ถาม หลักฐานเดียวคือ `137` กับ `OOMKilled=true` จำคู่นี้ไว้ จะได้ใช้แน่

`--memory-swap` คือยอดรวม memory กับ swap ตั้งให้เท่า `--memory` เพื่อไม่ให้ใช้ swap ถ้าไม่ตั้ง container ใช้ swap เพิ่มได้อีกเท่าตัวเมื่อเครื่องมี swap

CPU ต่างออกไป เกินแล้ว **ไม่ถูกปิด แค่ช้าลง** งานคำนวณชุดเดียวกัน วัดได้ดังนี้

| | เวลาที่รอจริง | เวลาที่ CPU ทำงาน |
|---|---|---|
| ไม่จำกัด | 1.54 วินาที | 1.54 วินาที |
| `--cpus 0.5` | 2.75 วินาที | 1.39 วินาที |

งานเท่าเดิม แต่ถูกสั่งหยุดรอเป็นช่วง ๆ แอปที่ "ช้าแบบไม่มีสาเหตุ" มักเป็นแบบนี้

## 10. Error ที่จะเจอในวันแรก

**ชื่อซ้ำ**

```text
docker: Error response from daemon: Conflict. The container name "/web" is already in use by container "db1fdae2e973...".
You have to remove (or rename) that container to be able to reuse that name.
```

มีตัวเดิมชื่อนี้อยู่ แม้ปิดไปแล้วก็ยังนับ ลบด้วย `docker rm web` ถ้าเป็นงานชั่วคราวให้ใส่ `--rm` ตั้งแต่แรก มันจะลบตัวเองเมื่อจบ

**Port ชนกัน**

```text
docker: Error response from daemon: failed to set up container networking: ... Bind for 127.0.0.1:8080 failed: port is already allocated
```

มีโปรแกรมอื่นใช้ 8080 อยู่ เปลี่ยนเลขหน้าเป็น 8081 จุดที่คนพลาดต่อคือ **container ถูกสร้างไว้แล้ว** แค่เปิดไม่สำเร็จ

```console
$ docker ps -a --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
NAMES     STATUS         PORTS
web2      Created
web       Up 2 seconds   127.0.0.1:8080->80/tcp
```

ดังนั้นสั่งซ้ำด้วยชื่อเดิมจะเจอ error ชื่อซ้ำต่อทันที ให้ `docker rm web2` ก่อน

**พิมพ์ชื่อ image ผิด**

```text
Unable to find image 'alpinee:latest' locally
docker: Error response from daemon: pull access denied for alpinee, repository does not exist or may require 'docker login'
```

ข้อความบอกว่าไม่มีสิทธิ์ แต่ส่วนใหญ่แค่สะกดผิด Docker Hub จงใจตอบรวมกัน เพื่อไม่บอกคนนอกว่ามี image ส่วนตัวชื่อนั้นอยู่จริงหรือไม่

**ลบไม่ได้**

```text
Error response from daemon: cannot remove container "web": container is running: stop the container before removing or force remove
```

หยุดก่อน หรือใช้ `docker rm -f web` ซึ่งเป็นการ kill ทันที ไม่รอให้ปิดเรียบร้อย

## 11. เก็บกวาด

Docker ไม่ลบอะไรเอง ใช้ไปสักพัก disk จะเต็ม ดูก่อนว่าใครกินที่

```console
$ docker system df
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          25        0         5.041GB   4.64GB (92%)
Containers      0         0         0B        0B
Local Volumes   10        0         107.8MB   107.8MB (100%)
Build Cache     99        0         926.6MB   542.5MB
```

`RECLAIMABLE` คือส่วนที่ไม่มีใครใช้อยู่ ลบจากปลอดภัยไปอันตราย

| คำสั่ง | ลบอะไร | เสี่ยงแค่ไหน |
|---|---|---|
| `docker container prune` | container ที่ปิดแล้ว | ชั้นเขียนได้และ log ของมันหายด้วย |
| `docker image prune` | image ที่ไม่มีชื่อแล้ว | ต่ำ |
| `docker builder prune` | build cache | ต่ำ แค่ build ครั้งหน้าช้า |
| `docker image prune -a` | ทุก image ที่ไม่มี container ใช้ | ต้องโหลดหรือ build ใหม่ |
| `docker volume prune -a` | volume ที่ไม่มี container ใช้ รวมที่ตั้งชื่อไว้ | **สูงมาก ข้อมูลหายถาวร** |

ข้อสุดท้ายต้องคิดทุกครั้ง volume ของ database ที่บังเอิญปิดอยู่ตอนนั้นนับว่า "ไม่มีใครใช้"

## แบบฝึก

ทำโดยปิดบทเรียนก่อน ติดจึงเปิดดู

1. เปิด nginx สองตัวพร้อมกันที่ port 8080 และ 8081 แก้หน้าแรกของตัวเดียว แล้วพิสูจน์ว่าอีกตัวไม่เปลี่ยน
2. เปิด `python:3.13-slim` แล้วใช้ Python ข้างในคำนวณเลข โดยเครื่องเราไม่ต้องมี Python
3. ใช้ `docker diff` กับตัวที่แก้ในข้อ 1 อธิบายทุกบรรทัดที่เห็น
4. เปิด `redis:8-alpine` เข้าไปใช้ `redis-cli` เก็บค่าหนึ่งค่า หยุดแล้วเปิดใหม่ ค่ายังอยู่ไหม ลบแล้วสร้างใหม่ล่ะ
5. **ทำให้พัง:** สร้างสถานการณ์ให้เกิด error ครบทั้งสี่แบบในหัวข้อ 10 แล้วแก้
6. **ทำให้พัง:** หาค่า `--memory` ต่ำสุดที่ `python:3.13-slim python -c "print('ok')"` ยังทำงานได้

<details><summary>แนวทาง</summary>

1. `docker run -d --name a -p 127.0.0.1:8080:80 nginx:alpine` และ `b` ที่ 8081 แต่ละ container มีชั้นเขียนได้ของตัวเอง
2. `docker run --rm -it python:3.13-slim` ไม่ต้องใส่คำสั่ง เพราะค่าเริ่มต้นของ image คือ `python3`
4. หยุดแล้วเปิดใหม่ยังอยู่ เพราะ Redis บันทึกลงไฟล์ตอนปิดเรียบร้อย และไฟล์อยู่ในชั้นเขียนได้ตัวเดิม ลบแล้วหาย
6. ไล่ลดทีละครึ่ง ดู `docker inspect` หรือ exit code 137 Docker ไม่ยอมให้ต่ำกว่า 6 MB
</details>

## เช็กความเข้าใจ

ตอบออกเสียงก่อนเปิดเฉลย

1. image กับ container ต่างกันอย่างไร
2. `docker run -d ubuntu` แล้ว container ปิดทันทีด้วย exit 0 เกิดอะไรขึ้น
3. เพื่อนเข้าไปแก้ config ใน container ของระบบจริง เว็บหายแล้ว ปัญหาคืออะไร
4. `-p 8080:80` กับ `-p 127.0.0.1:8080:80` ต่างกันอย่างไร
5. container จบด้วย 137 มีสาเหตุอะไรได้บ้าง แยกอย่างไร
6. แก้ค่า `-e` ของ container ที่เปิดอยู่ได้ไหม

<details><summary>เฉลย</summary>

1. image คือชุดไฟล์ที่อ่านได้อย่างเดียว container คือโปรแกรมที่เปิดจาก image พร้อมชั้นเขียนได้ของตัวเอง
2. โปรแกรมหลักคือ shell ไม่มีใครพิมพ์อะไรให้จึงจบปกติ และ container จบตาม
3. การแก้อยู่ในชั้นเขียนได้ หายเมื่อสร้างใหม่ และไม่มีบันทึก ต้องแก้ที่ต้นทางแล้ว deploy
4. แบบแรกรับจากทุก address ของเครื่อง แบบหลังรับเฉพาะจากเครื่องนี้
5. ถูก SIGKILL อาจเพราะ memory เกิน (`OOMKilled` เป็น `true`) หรือปิดไม่ทัน 10 วินาทีหลัง `docker stop` หรือมีคนสั่ง `docker kill`
6. ไม่ได้ ต้องลบแล้วสร้างใหม่ด้วยค่าใหม่
</details>

## อ่านต่อ

[docker container run](https://docs.docker.com/reference/cli/docker/container/run/) · [Resource constraints](https://docs.docker.com/engine/containers/resource_constraints/) · [Port publishing](https://docs.docker.com/engine/network/port-publishing/)

[← บทที่ 4](../04-containers.md) · [ถัดไป: 4.2 เขียน Dockerfile →](2-build.md)
