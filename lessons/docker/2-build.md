# 4.2 เขียน Dockerfile

**จบตอนนี้ทำได้:** เขียน Dockerfile ให้แอปของตัวเอง ทำให้ build เร็ว image เล็ก ปิดตัวเรียบร้อย และอธิบายเหตุผลของทุกบรรทัดได้

**เวลา:** ประมาณ 3 ชั่วโมงรวมแบบฝึก · **ต้องรู้ก่อน:** [4.1](1-run.md)

ตอนนี้ใช้วิธีเริ่มจาก Dockerfile ที่แย่แต่ใช้ได้ แล้วแก้ทีละปัญหา เพราะ Dockerfile ที่สวยทุกบรรทัดมีที่มาจากปัญหาจริงอย่างใดอย่างหนึ่ง ถ้ารู้ปัญหา จะไม่ต้องท่องจำ

## 1. Dockerfile คืออะไร

สมมติไม่มี Dockerfile เราสร้าง image เองได้แบบนี้ เปิด container จาก `python:3.13-slim` เข้าไปคัดลอกโค้ด พิมพ์ `pip install` แล้วสั่ง `docker commit` เพื่อบันทึกผลเป็น image ใหม่ วิธีนี้ใช้ได้ แต่เดือนหน้าไม่มีใครรู้ว่าข้างในถูกทำอะไรไปบ้าง และทำซ้ำไม่ได้

**Dockerfile คือการเขียนขั้นตอนเหล่านั้นเป็นไฟล์ข้อความ** อ่านได้ ตรวจใน pull request ได้ และได้ผลใกล้เคียงเดิมทุกครั้งที่สั่ง

## 2. ฉบับแรก

ใช้แอปย่อ URL ใน [`labs/demo`](../../labs/demo) ให้คัดลอกออกมาที่โฟลเดอร์ใหม่ เพื่อไม่ให้ทับของเดิม

```bash
mkdir ~/docker-lab && cd ~/docker-lab
cp ~/Lean-Devops/labs/demo/{app.py,requirements.txt} .
```

ปรับ path ให้ตรงกับที่ clone ไว้ แล้วสร้างไฟล์ชื่อ `Dockerfile` (D ใหญ่ ไม่มีนามสกุล)

```dockerfile
FROM python:3.13-slim
WORKDIR /app
COPY . .
RUN pip install -r requirements.txt
CMD python app.py
```

| บรรทัด | ความหมาย |
|---|---|
| `FROM` | เริ่มจาก image ไหน ไม่ต้องลง Python เอง เพราะมีคนทำไว้แล้ว |
| `WORKDIR` | ไปที่โฟลเดอร์นี้ ถ้ายังไม่มีจะสร้างให้ คำสั่งหลังจากนี้ทำงานที่นี่ |
| `COPY . .` | คัดลอกจากเครื่องเรา (จุดแรก) ไปยัง `WORKDIR` (จุดหลัง) |
| `RUN` | รันคำสั่ง **ตอน build** ผลที่ได้ถูกบันทึกลง image |
| `CMD` | คำสั่งที่จะรัน **ตอนเปิด container** ตอน build แค่จดไว้ |

ความต่างของ `RUN` กับ `CMD` คือจุดที่สับสนกันมากที่สุด ถ้าเขียน `RUN python app.py` การ build จะค้าง เพราะแอปเปิดขึ้นมาแล้วไม่จบ ถ้าเขียน `CMD pip install ...` ก็จะต้องติดตั้งใหม่ทุกครั้งที่เปิด

```bash
docker build -t m:1 .
```

`-t m:1` ตั้งชื่อ จุดท้ายคำสั่งคือ **build context** หรือโฟลเดอร์ที่ยอมให้ build หยิบไฟล์ได้

### อ่าน output ของการ build

ใส่ `--progress=plain` เพื่อเห็นครบทุกบรรทัด (ตัดให้สั้น)

```text
#6 [stage-0 2/4] WORKDIR /app
#6 DONE 0.0s
#7 [stage-0 3/4] COPY . .
#7 DONE 0.0s
#8 [stage-0 4/4] RUN pip install -r requirements.txt
#8 1.811 Collecting Flask==3.1.3 (from -r requirements.txt (line 1))
#8 3.811 Successfully installed Flask-3.1.3 blinker-1.9.0 click-8.5.1 gunicorn-27.0.1 ...
#8 DONE 3.9s
#9 exporting to image
#9 DONE 1.3s

 1 warning found (use docker --debug to expand):
 - JSONArgsRecommended: JSON arguments recommended for CMD to prevent unintended behavior related to OS signals (line 5)
```

- `#8` คือหมายเลขขั้นงาน บรรทัดที่ขึ้นต้นด้วยเลขเดียวกันมาจากขั้นเดียวกัน หลายขั้นอาจสลับกันเพราะทำพร้อมกัน
- `[stage-0 4/4]` ขั้นที่ 4 จาก 4 ของ stage แรก
- `1.811` คือวินาทีนับจากเริ่มขั้นนั้น
- **คำเตือนท้ายสุดมีประโยชน์จริง** เราจะเจอว่ามันเตือนเรื่องอะไรในปัญหาที่ 2

แอปใช้ได้แล้ว แต่มีปัญหาซ่อนอยู่ห้าข้อ

## 3. ปัญหาที่ 1: แก้โค้ดบรรทัดเดียว ต้องติดตั้งใหม่หมด

เพิ่ม comment หนึ่งบรรทัดใน `app.py` แล้ว build ใหม่ ใช้ **5.1 วินาที** เท่าครั้งแรก เพราะ `pip install` ทำใหม่ทั้งที่ `requirements.txt` ไม่เปลี่ยน แอปจริงที่มี library 200 ตัวจะกลายเป็นหลายนาทีต่อการแก้หนึ่งครั้ง

### Cache ทำงานอย่างไร

แต่ละคำสั่งที่เปลี่ยนไฟล์สร้าง **layer** หนึ่งชั้น Docker เก็บ layer เก่าไว้ และก่อนทำแต่ละขั้นจะถามว่า "เคยทำสิ่งนี้บนฐานเดียวกันนี้หรือยัง" ถ้าเคยก็หยิบของเดิม กฎมีสามข้อ

1. **`COPY` ดูที่เนื้อหาไฟล์** เวลาแก้ไขไฟล์ไม่เกี่ยว ทดสอบแล้ว `touch app.py` ไม่ทำให้ cache เสีย
2. **`RUN` ดูแค่ตัวหนังสือของคำสั่ง** ไม่ได้ดูว่าผลของมันเปลี่ยนไปหรือยัง
3. **ชั้นไหนต้องทำใหม่ ทุกชั้นถัดไปต้องทำใหม่ตาม** เพราะฐานเปลี่ยนแล้ว

([Docker: cache invalidation](https://docs.docker.com/build/cache/invalidation/))

```mermaid
flowchart LR
  subgraph bad[แบบแรก]
    direction TB
    A1[FROM ✓] --> A2[WORKDIR ✓] --> A3[COPY . . ✗ app.py เปลี่ยน] --> A4[RUN pip install ✗ ทำใหม่ตาม]
  end
  subgraph good[แบบแก้แล้ว]
    direction TB
    B1[FROM ✓] --> B2[WORKDIR ✓] --> B3[COPY requirements.txt ✓] --> B4[RUN pip install ✓] --> B5[COPY app.py ✗ เร็วมาก]
  end
```

ต้นเหตุคือ `COPY . .` อยู่ก่อน `pip install` โค้ดเปลี่ยนนิดเดียวก็พาขั้นที่ช้าที่สุดพังไปด้วย วิธีแก้คือ **เรียงจากสิ่งที่เปลี่ยนน้อยไปหาสิ่งที่เปลี่ยนบ่อย**

```dockerfile
FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .
CMD ["python", "app.py"]
```

แก้ `app.py` แล้ว build อีกครั้ง

```text
#6 [stage-0 3/5] COPY requirements.txt .
#6 CACHED
#8 [stage-0 4/5] RUN pip install --no-cache-dir -r requirements.txt
#8 CACHED
#9 [stage-0 5/5] COPY app.py .
```

| หลังแก้โค้ดหนึ่งบรรทัด | เวลา |
|---|---|
| แบบแรก | 5.1 วินาที |
| แบบเรียงใหม่ | 0.3 วินาที |

ใช้ได้กับทุกภาษา คัดลอก `package.json` กับ lock file ก่อน `npm ci`, คัดลอก `go.mod` ก่อน `go mod download`

> **เรื่องจริงระหว่างทำบทนี้:** สั่ง build แบบแรกซ้ำโดยไม่แก้อะไร แต่ cache ก็ไม่ติด สาเหตุคือสั่ง `docker build ... > o.log` ไฟล์ `o.log` เกิดในโฟลเดอร์เดียวกัน `COPY . .` จึงเห็นไฟล์ใหม่ทุกครั้ง ถ้า cache ไม่เคยติด ให้สงสัยไฟล์ที่เปลี่ยนเองก่อน เช่น log, `.git` หรือไฟล์ของ editor

### กฎข้อ 2 มีด้านมืด

`RUN apt-get update` ถูก cache ไว้ตลอดตราบที่ตัวหนังสือไม่เปลี่ยน ถ้าแยกเป็นสองบรรทัด

```dockerfile
RUN apt-get update
RUN apt-get install -y curl
```

สามเดือนต่อมาเพิ่ม `git` ในบรรทัดที่สอง Docker ใช้รายชื่อ package **เมื่อสามเดือนก่อน** จาก cache แล้วไปโหลดไฟล์ที่ถูกลบออกจาก server ไปแล้ว ผลคือ error 404 ที่ไม่มีใครเข้าใจ จึงต้องเขียนรวมกันเสมอ

```dockerfile
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl git \
    && rm -rf /var/lib/apt/lists/*
```

ด้านมืดอีกข้อคือ **security patch ไม่เข้ามาเอง** ต้องสั่งเป็นระยะด้วย `docker build --pull --no-cache .` โดย `--pull` ไปถามหา base image ใหม่ ส่วน `--no-cache` ทำทุกขั้นใหม่ สองตัวนี้ทำงานคนละส่วน ควรใช้คู่กัน ([best practices](https://docs.docker.com/build/building/best-practices/))

## 4. ปัญหาที่ 2: หยุดช้า 10 วินาทีทุกครั้ง

```console
$ docker run -d --name p1 m:1
$ docker top p1 -o pid,ppid,args
PID                 PPID                COMMAND
20370               20344               /bin/sh -c python app.py
20385               20370               python app.py
$ time docker stop p1
real	0m10.155s
$ docker inspect p1 -f '{{.State.ExitCode}}'
137
```

มีโปรแกรมสองตัว PID 1 ใน container คือ `/bin/sh` ไม่ใช่แอปของเรา `docker stop` ส่ง SIGTERM ไปที่ `sh` ซึ่งไม่ส่งต่อให้ลูก แอปจึงไม่เคยรู้ว่าถูกขอให้ปิด

`CMD` เขียนได้สองแบบ

| แบบ | เขียน | Docker รันจริง |
|---|---|---|
| **Shell form** | `CMD python app.py` | `/bin/sh -c "python app.py"` |
| **Exec form** | `CMD ["python", "app.py"]` | `python app.py` ตรง ๆ |

Exec form เป็น JSON จึง **ต้องใช้ฟันหนู `"` เท่านั้น** และไม่มี shell มาแปลงตัวแปรให้ `CMD ["echo", "$HOME"]` จะพิมพ์คำว่า `$HOME` ออกมาตรง ๆ

เปลี่ยนเป็น exec form แล้ว หายไหม

```console
$ docker top p2 -o pid,ppid,args
PID                 PPID                COMMAND
20431               20405               python app.py
$ time docker stop p2
real	0m10.139s
```

**ยัง 10 วินาทีเท่าเดิม** บทความจำนวนมากจบแค่ "ใช้ exec form" ซึ่งเป็นแค่ครึ่งเดียว ตอนนี้ Python เป็น PID 1 และได้รับ SIGTERM จริง แต่ **ไม่มีโค้ดรับไว้** และ kernel ไม่ใช้พฤติกรรมเริ่มต้นกับ PID 1 สัญญาณจึงถูกทิ้ง ต้องครบทั้งสองข้อ

1. แอปต้องเป็น PID 1 (exec form)
2. แอปต้องจัดการ SIGTERM

ทดสอบด้วยโปรแกรมเล็ก ๆ ที่เพิ่มการรับสัญญาณ

```python
import signal, sys, time

def bye(*_):
    print("ได้ SIGTERM กำลังปิดงาน", flush=True)
    sys.exit(0)

signal.signal(signal.SIGTERM, bye)
print("เริ่ม", flush=True)
while True:
    time.sleep(1)
```

| | เวลาหยุด | exit code |
|---|---|---|
| ไม่มี `signal.signal` | 10.15 วินาที | 137 |
| มี | 0.12 วินาที | 0 |

ในงานจริงมักไม่ต้องเขียนเอง web server ที่ใช้ production เช่น gunicorn รับสัญญาณให้อยู่แล้ว และควรใช้แทน `python app.py` ซึ่งเป็น server สำหรับพัฒนา

```dockerfile
CMD ["gunicorn", "--bind", "0.0.0.0:8080", "--threads", "4", "app:create_app()"]
```

`demo` ใช้แบบนี้ หยุดใน 0.39 วินาทีและจบด้วย 0 ถ้าแก้แอปไม่ได้จริง ๆ ใช้ `docker run --init` ให้ Docker ใส่โปรแกรมเล็ก ๆ มาเป็น PID 1 แทน

## 5. ปัญหาที่ 3: ไฟล์ที่ไม่ควรเข้าไป

`COPY . .` เอาทุกอย่างในโฟลเดอร์ ลองวางไฟล์ขนาด 200 MB กับ `.env` ที่มีรหัสไว้

```console
$ docker build -t m:big .
#5 [internal] load build context
#5 transferring context: 209.77MB 0.7s done
$ docker run --rm m:big ls -A /app
.env
app.py
big.bin
requirements.txt
$ docker images m:big
IMAGE   ID             DISK USAGE   CONTENT SIZE
m:big   866d2de176f6        426MB         53.3MB
```

ไฟล์ขยะเข้าไปครบ และที่แย่กว่าคือ **รหัสผ่านใน `.env` อยู่ใน image** ใครได้ image ไปก็อ่านได้ แก้ด้วย `.dockerignore` ที่ระดับเดียวกับ Dockerfile

```text
.git
.env
*.env
.venv
node_modules
__pycache__
*.log
*.bin
```

build ใหม่

```console
#5 transferring context: 124B 0.0s done
$ docker run --rm m:big ls -A /app
.dockerignore
app.py
requirements.txt
```

จาก 209 MB เหลือ 124 byte ใช้สองชั้นป้องกันไปด้วยกัน คือมี `.dockerignore` **และ** ระบุชื่อไฟล์ใน `COPY` แทน `. .` เมื่อทำได้

### Build context กับ error ที่มากับมัน

```dockerfile
COPY ../secret /x
```

```text
ERROR: failed to build: failed to solve: failed to compute cache key: failed to calculate checksum of ref ...: "/secret": not found
```

ไฟล์มีอยู่จริง แต่อยู่ **นอก context** build มองไม่เห็นอะไรนอกโฟลเดอร์ที่ส่งไป เหตุผลคือคนทำ build คือ daemon ซึ่งอาจอยู่คนละเครื่อง มันเห็นเฉพาะสิ่งที่ client ส่งให้ error `not found` จาก `COPY` จึงมีสองสาเหตุหลัก คือไฟล์อยู่นอก context หรือถูก `.dockerignore` กันไว้

ถ้าจำเป็นต้องใช้ไฟล์ข้างบน ให้เปลี่ยน context แล้วชี้ Dockerfile แทน

```bash
docker build -f service/Dockerfile ..
```

## 6. ปัญหาที่ 4: รันเป็น root

ไม่ระบุอะไร แอปจะทำงานเป็น root ถ้ามีช่องโหว่ให้คนนอกสั่งคำสั่งได้ เขาได้ root ใน container ทันที และเป็น UID เดียวกับ root ของเครื่องแม่ เพิ่มบรรทัดเดียว

```dockerfile
USER 10001
```

- ใช้ **ตัวเลข** ไม่ต้องสร้างผู้ใช้ก่อน และ Kubernetes ตรวจได้ว่าไม่ใช่ root
- วางหลัง `RUN` ที่ต้องใช้สิทธิ์ root เช่น `apt-get install` เพราะมีผลกับทุกคำสั่งหลังจากนั้น
- ไฟล์ที่ `COPY` ยังเป็นของ root แอปอ่านได้แต่เขียนทับโค้ดตัวเองไม่ได้ ซึ่งเป็นเรื่องดี
- port ต่ำกว่า 1024 ให้ย้ายไปใช้เลขสูง เช่น 8080 แล้วค่อยต่อเป็น 80 ที่ `-p`

ถ้าแอปต้องเขียนบางโฟลเดอร์ ให้เปิดเฉพาะโฟลเดอร์นั้น

```dockerfile
RUN mkdir /data && chown 10001 /data
USER 10001
```

## 7. ปัญหาที่ 5: image ใหญ่เกินจำเป็น

### ลบในบรรทัดถัดไปไม่ช่วย

```dockerfile
# แบบ 1
RUN dd if=/dev/zero of=/big bs=1M count=100
RUN rm /big
```

```dockerfile
# แบบ 2
RUN dd if=/dev/zero of=/big bs=1M count=100 && rm /big
```

```console
$ docker images z
IMAGE   ID             DISK USAGE   CONTENT SIZE
z:1     8a7cc8a4867b        118MB         3.98MB
z:2     d1072ebec514         13MB         3.88MB
```

ผลลัพธ์ปลายทางเหมือนกัน คือไม่มีไฟล์ `/big` แต่ต่างกัน 105 MB เพราะ layer ที่สร้างแล้ว **แก้ไม่ได้** `rm` ในขั้นถัดไปแค่วางป้ายว่า "ไม่มีไฟล์นี้" ทับไว้ นี่คือเหตุผลที่ `apt-get install` กับ `rm -rf /var/lib/apt/lists/*` ต้องอยู่ `RUN` เดียวกัน

`DISK USAGE` คือที่ที่ใช้จริงบนเครื่อง ส่วน `CONTENT SIZE` คือขนาดบีบอัดที่ส่งผ่าน network ตัวอย่างนี้เป็นเลข 0 ล้วน จึงบีบได้เกือบหมด

ดูว่าชั้นไหนใหญ่

```console
$ docker history m:2 --format 'table {{.Size}}\t{{.CreatedBy}}'
SIZE      CREATED BY
0B        CMD ["python" "app.py"]
12.3kB    COPY app.py . # buildkit
26.3MB    RUN /bin/sh -c pip install --no-cache-dir -r requirements.txt …
12.3kB    COPY requirements.txt . # buildkit
8.19kB    WORKDIR /app
40.5MB    RUN /bin/sh -c set -eux;   savedAptMark="$(a…
88MB      # debian.sh --arch 'amd64' out/ 'trixie' '@1…
```

อ่านจากล่างขึ้นบน Debian 88 MB, Python 40 MB, library ของเรา 26 MB และโค้ด 12 kB

### Multi-stage: ไม่เอาเครื่องมือก่อสร้างไปด้วย

ภาษาที่ต้อง compile เห็นผลชัดที่สุด ตัวอย่าง Go ใน [`labs/docker/go`](../../labs/docker/go) แบบเดียวจบ

```dockerfile
FROM golang:1.27-alpine
WORKDIR /src
COPY . .
RUN CGO_ENABLED=0 go build -o /hello .
CMD ["/hello"]
```

ผลคือ image ที่มีทั้ง compiler, source code และ cache ติดไปด้วย ทั้งที่ตอนรันใช้แค่ไฟล์เดียว **Multi-stage** แก้โดยมี `FROM` หลายครั้ง แต่ละครั้งเริ่ม image ใหม่ และคัดลอกข้ามกันเฉพาะผลลัพธ์

```dockerfile
FROM golang:1.27-alpine AS build
WORKDIR /src
COPY . .
RUN CGO_ENABLED=0 go build -o /out/hello .

FROM scratch
COPY --from=build /out/hello /hello
USER 10001
ENTRYPOINT ["/hello"]
```

เฉพาะ stage สุดท้ายกลายเป็น image `scratch` คือ image ว่างเปล่าไม่มีไฟล์เลย

| | พื้นที่บน disk | ขนาดที่ส่ง |
|---|---|---|
| stage เดียว | 509 MB | 102 MB |
| multi-stage | 8.38 MB | 2.53 MB |

**แต่อย่าคาดหวังแบบนี้กับทุกภาษา** Python ยังต้องมีตัว Python ตอนรัน แบบ stage เดียวที่เขียนดีได้ 211 MB ส่วน `demo` ที่เป็น multi-stage ได้ 214 MB แทบไม่ต่าง multi-stage กับ Python คุ้มเมื่อต้องติดตั้งเครื่องมืออย่าง `gcc` เพื่อ compile library

### เลือก base image

| แบบ | มี shell | เหมาะกับ |
|---|---|---|
| ปกติ เช่น `python:3.13` | มี | stage build ที่ต้อง compile |
| `slim` | มี | **ค่าเริ่มต้นที่ดี** |
| `alpine` | มี | เครื่องมือเล็ก ๆ ใช้ C library ชื่อ musl แทน glibc library บางตัวจึงต้อง compile เองหรือทำงานต่างไป |
| distroless | ไม่มี | production ที่อยากลดสิ่งที่โจมตีได้ |
| `scratch` | ไม่มี | โปรแกรมไฟล์เดียวที่ไม่พึ่งอะไร |

อย่าใช้ `python:latest` วันหนึ่งจะกลายเป็น Python รุ่นใหม่โดยที่เราไม่ได้ตั้งใจ

## 8. ฉบับที่ใช้จริง

รวมทุกข้อ นี่คือ [`labs/demo/Dockerfile`](../../labs/demo/Dockerfile) เกือบทุกบรรทัดมาจากปัญหาข้างบน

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
ARG APP_VERSION=dev
ENV APP_VERSION=$APP_VERSION PYTHONUNBUFFERED=1
USER 10001
EXPOSE 8080
HEALTHCHECK --interval=5s --timeout=3s --start-period=10s --retries=3 \
  CMD ["/venv/bin/python", "-c", "import urllib.request as u; u.urlopen('http://127.0.0.1:8080/healthz', timeout=2)"]
CMD ["/venv/bin/gunicorn", "--bind", "0.0.0.0:8080", "--threads", "4", "--worker-tmp-dir", "/dev/shm", "--no-control-socket", "app:create_app()"]
```

บรรทัดที่ยังไม่ได้อธิบาย

- **`python -m venv /venv`** รวม library ไว้โฟลเดอร์เดียว คัดลอกข้าม stage ได้ด้วย `COPY` เดียว
- **`ARG`** ค่าที่ส่งตอน build ด้วย `--build-arg APP_VERSION=1.2.0` ไม่มีอยู่ตอนรัน **`ENV`** อยู่ต่อใน container จึงเขียนคู่กันเพื่อส่งต่อค่า **ทั้งสองตัวอ่านย้อนจาก image ได้ ห้ามใส่ความลับ**
- **`PYTHONUNBUFFERED=1`** ให้ log ออกทันที
- **`EXPOSE 8080`** เป็นแค่ป้ายบอกคนอ่าน **ไม่ได้เปิด port** ต้องใช้ `-p` อยู่ดี
- **`HEALTHCHECK`** ให้ Docker ถามแอปเป็นระยะว่ายังตอบไหม image นี้ไม่มี `curl` จึงใช้ Python
- **`0.0.0.0`** รับจากทุก address ถ้าเป็น `127.0.0.1` จะรับเฉพาะจากใน container เอง ([ตอน 4.4](4-network.md))

## 9. ENTRYPOINT กับ CMD

คำสั่งที่รันจริงคือ **ENTRYPOINT ต่อด้วย CMD**

```dockerfile
FROM alpine
ENTRYPOINT ["echo", "E"]
CMD ["C"]
```

| สั่ง | ผล | เพราะ |
|---|---|---|
| `docker run --rm ec` | `E C` | ต่อกันตามปกติ |
| `docker run --rm ec X` | `E X` | สิ่งที่พิมพ์ท้ายคำสั่งแทนที่ `CMD` |
| `docker run --rm --entrypoint date ec` | วันที่ | แทนที่ `ENTRYPOINT` และทิ้ง `CMD` เดิม |

ผลที่ตามมาคือ image ที่มี `ENTRYPOINT` เปิด shell แบบธรรมดาไม่ได้ `docker run ec sh` จะได้ `E sh` ไม่ใช่ shell ตัวอย่าง Go ข้างบนยิ่งหลอกตา สั่ง `docker run g:multi sh` แล้วค้างเงียบ เพราะกลายเป็น `/hello sh` คือเปิดเว็บ server ตามปกติ ต้องใช้ `--entrypoint sh` (ถ้า image มี shell)

**เลือกอย่างไร**

- แอปทั่วไปใช้ `CMD` อย่างเดียว
- image ที่เป็นเครื่องมือ เช่น ตัวแปลงไฟล์ ใช้ `ENTRYPOINT` เป็นโปรแกรม และ `CMD` เป็นตัวเลือกเริ่มต้น
- ต้องเตรียมอะไรก่อนเปิด ใช้ script เป็น `ENTRYPOINT` และจบด้วย `exec "$@"`

```sh
#!/bin/sh
set -e
: "${REDIS_URL:?ต้องตั้ง REDIS_URL}"
exec "$@"
```

`"$@"` คือทุกอย่างที่มาจาก `CMD` ส่วน `exec` ทำให้แอป **แทนที่** shell ตัวนี้ แทนที่จะเป็นลูกของมัน แอปจึงเป็น PID 1 และได้รับ SIGTERM ลืมคำว่า `exec` คำเดียว ปัญหาที่ 2 กลับมาทันที

หลีกเลี่ยง `ENTRYPOINT` แบบ shell form เพราะมันเมินทั้ง `CMD` และสิ่งที่พิมพ์ต่อท้าย ทดสอบ `ENTRYPOINT echo E` แล้วสั่ง `docker run es X` ได้แค่ `E`

## 10. `COPY` หรือ `ADD`

ใช้ `COPY` เป็นหลัก `ADD` ทำได้มากกว่า คือแตกไฟล์ tar และโหลดจาก URL ให้เอง ซึ่งเป็นความประหลาดใจถ้าไม่ได้ตั้งใจ กรณีที่ `ADD` เหมาะคือโหลดไฟล์จากเน็ตพร้อมตรวจลายนิ้วมือด้วย `ADD --checksum=sha256:... https://...`

เปลี่ยนเจ้าของไฟล์ให้ใช้ `COPY --chown=10001 . .` อย่าใช้ `RUN chown -R` ทีหลัง เพราะไฟล์ทั้งหมดจะถูกคัดลอกซ้ำลงอีก layer ขนาดเพิ่มเป็นสองเท่า

## 11. ให้ Docker ตรวจให้ก่อน build

```console
$ docker build --check .
Check complete, 2 warnings have been found!

WARNING: SecretsUsedInArgOrEnv
Do not use ARG or ENV instructions for sensitive data (ENV "API_TOKEN")

WARNING: JSONArgsRecommended
JSON arguments recommended for CMD to prevent unintended behavior related to OS signals
```

ไม่ build จริง แค่อ่านแล้วเตือน ใช้เวลาไม่ถึงวินาที เหมาะจะใส่เป็นขั้นแรกใน CI ดูรายการทั้งหมดที่ [build checks](https://docs.docker.com/build/checks/)

## สรุปเป็นคำถามตรวจงาน

อ่าน Dockerfile ของใครก็ตามด้วยคำถามเหล่านี้

- [ ] base image ระบุเวอร์ชันไหม
- [ ] ไฟล์รายชื่อ dependency ถูกคัดลอกก่อนโค้ดไหม
- [ ] `update`, `install` และลบ cache อยู่ `RUN` เดียวกันไหม
- [ ] มี `.dockerignore` ที่กัน `.env` กับ `.git` ไหม
- [ ] มี `USER` ที่ไม่ใช่ root ไหม
- [ ] `CMD` เป็น exec form และแอปรับ SIGTERM ไหม
- [ ] มีความลับใน `ARG`, `ENV` หรือไฟล์ที่ `COPY` ไหม
- [ ] เครื่องมือ build หลุดไปใน image สุดท้ายไหม

## แบบฝึก

1. ทำตามทั้งตอนกับแอปของตัวเอง เริ่มจากแบบแย่แล้วแก้ทีละข้อ จดเวลาและขนาดก่อนหลัง
2. เขียน Dockerfile ให้ภาษาที่ไม่เคยทำ โดยไม่เปิดดูตัวอย่าง แล้วเทียบกับ [`labs/docker/node`](../../labs/docker/node) หรือ [`go`](../../labs/docker/go)
3. เขียน entrypoint script ที่ไม่ยอมเปิด `demo` ถ้าไม่มี `REDIS_URL` แล้วพิสูจน์ว่า `docker stop` ยังเร็วอยู่
4. **ทำให้พัง:** ลบ `exec` ออกจาก script ในข้อ 3 วัดเวลาหยุดอีกครั้ง
5. **ทำให้พัง:** ย้าย `USER 10001` ไปไว้ก่อน `RUN apt-get install` อ่าน error
6. **โจทย์ซ่อม:** [drill ข้อ 1, 3 และ 4](../../labs/docker/drills)

## เช็กความเข้าใจ

1. แก้ `app.py` แล้วทำไม `pip install` ถูกทำใหม่ในแบบแรก
2. ใช้ exec form แล้วแต่ยังหยุดช้า 10 วินาที เหลือสาเหตุอะไร
3. `RUN` กับ `CMD` ทำงานเมื่อไร
4. ทำไมการลบไฟล์ใน `RUN` ถัดไปไม่ทำให้ image เล็กลง
5. ใส่ `EXPOSE 8080` แล้วทำไม browser ยังเข้าไม่ได้
6. image ของเรา build ผ่าน cache มาหกเดือน มีความเสี่ยงอะไร

<details><summary>เฉลย</summary>

1. `COPY . .` อยู่ก่อน เนื้อหาเปลี่ยนจึงต้องทำใหม่ และทุกชั้นถัดไปต้องทำใหม่ตาม
2. แอปไม่ได้เขียนรับ SIGTERM และ kernel ไม่ใช้พฤติกรรมเริ่มต้นกับ PID 1
3. `RUN` ตอน build, `CMD` ตอนเปิด container
4. layer เดิมแก้ไม่ได้ ชั้นใหม่แค่วางป้ายบังไว้
5. `EXPOSE` เป็นแค่เอกสาร ต้อง `-p`
6. ไม่ได้รับ security patch ของ base image และ package เพราะ `RUN` ดูแค่ตัวหนังสือของคำสั่ง ต้อง build ด้วย `--pull --no-cache` เป็นระยะ
</details>

## อ่านต่อ

[Building best practices](https://docs.docker.com/build/building/best-practices/) · [Dockerfile reference](https://docs.docker.com/reference/dockerfile/) · [Cache invalidation](https://docs.docker.com/build/cache/invalidation/) · [Multi-stage](https://docs.docker.com/build/building/multi-stage/)

[← 4.1](1-run.md) · [ถัดไป: 4.3 ข้อมูล →](3-data.md)
