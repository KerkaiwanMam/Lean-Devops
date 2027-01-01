# 4.6 Dockerfile ขั้นสูง

**จบตอนนี้ทำได้:** ทำให้ build เร็วแม้ dependency เปลี่ยน ใช้ความลับตอน build โดยไม่หลุดเข้า image สร้าง image สำหรับหลาย CPU และหาสาเหตุเมื่อ build พัง

**เวลา:** ประมาณ 2–3 ชั่วโมงรวมแบบฝึก · **ต้องรู้ก่อน:** [4.2](2-build.md)

โค้ดตัวอย่างอยู่ใน [`labs/docker`](../../labs/docker) และมี [pipeline](../../.github/workflows/docker-lab.yml) ตรวจว่ารันได้

## 1. BuildKit: ตัว build ของจริง

`docker build` รุ่นปัจจุบันส่งงานให้โปรแกรมชื่อ **BuildKit** มันไม่ได้อ่าน Dockerfile แล้วทำจากบนลงล่างตรง ๆ แต่วาดเป็นแผนผังว่าอะไรต้องใช้อะไรก่อน แล้ว

- **ทำพร้อมกัน** ในส่วนที่ไม่ขึ้นต่อกัน เช่น stage ของ frontend กับ backend
- **ข้าม** stage ที่ไม่มีใครใช้

ข้อสองใช้ประโยชน์ได้ ใส่ stage สำหรับทดสอบไว้ในไฟล์เดียวกัน แล้วเลือกด้วย `--target`

```dockerfile
FROM python:3.13-slim AS base
WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY app.py .

FROM base AS test
COPY requirements-dev.txt test_app.py ./
RUN pip install -r requirements-dev.txt
RUN pytest

FROM base AS final
USER 10001
CMD ["gunicorn", "app:create_app()"]
```

```bash
docker build --target test .        # รันทดสอบใน CI
docker build -t my-app .            # ได้ final และ pytest ไม่ถูกรัน
```

บรรทัดที่สอง **ไม่รันทดสอบ** เพราะ `final` ไม่ได้ใช้ `test` ต้องสั่งสองคำสั่งใน CI

## 2. Cache mount: เร็วแม้ชั้นนั้นต้องทำใหม่

layer cache มีแค่สองทาง ใช้ได้ทั้งขั้นหรือทำใหม่ทั้งขั้น เพิ่ม library หนึ่งตัวใน `requirements.txt` ก็ต้องโหลดใหม่ทั้ง 200 ตัว **Cache mount** คือโฟลเดอร์ที่คงอยู่ข้ามการ build แต่ไม่ติดไปกับ image

```dockerfile
RUN --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 go build -o /out/hello .
```

วัดกับ [`labs/docker/go`](../../labs/docker/go) หลังเพิ่ม comment หนึ่งบรรทัด ชั้น `go build` ต้องทำใหม่ทั้งสองแบบ

| | เวลา |
|---|---|
| ไม่มี cache mount | 9.1 วินาที |
| มี cache mount | 0.8 วินาที |

แบบแรก compile library มาตรฐานของ Go ใหม่ทั้งหมด แบบหลัง compile เฉพาะไฟล์ที่เปลี่ยน

| เครื่องมือ | `target` |
|---|---|
| pip | `/root/.cache/pip` (ต้อง **ไม่ใส่** `--no-cache-dir`) |
| npm | `/root/.npm` |
| Go | `/root/.cache/go-build` และ `/go/pkg/mod` |
| apt | `/var/cache/apt` และ `/var/lib/apt` พร้อม `sharing=locked` เพราะ apt ใช้พร้อมกันหลายตัวไม่ได้ |

([optimize cache](https://docs.docker.com/build/cache/optimize/))

**ข้อควรจำ** ถ้า `USER` ไม่ใช่ root path ของ cache จะเปลี่ยนตาม home ของผู้ใช้นั้น และ build ต้องสำเร็จได้แม้ cache ว่างเปล่า เพราะ Docker ลบทิ้งเมื่อไรก็ได้

### ใน CI ต้องทำต่างไป

runner ของ GitHub Actions เป็นเครื่องใหม่ทุกครั้ง ทั้ง layer cache และ cache mount จึงเริ่มจากศูนย์ ต้องฝาก layer cache ไว้ข้างนอก

```bash
docker buildx build \
  --cache-from type=registry,ref=ghcr.io/me/app:buildcache \
  --cache-to type=registry,ref=ghcr.io/me/app:buildcache,mode=max \
  -t ghcr.io/me/app:1.0.0 --push .
```

`mode=max` เก็บทุก stage ค่าเริ่มต้น `min` เก็บเฉพาะชั้นของ image สุดท้าย ซึ่งกับ multi-stage คือเก็บส่วนที่เร็วอยู่แล้ว และทิ้งส่วนที่ช้าไป วิธีใช้ใน GitHub Actions อยู่ใน[บท 5.5](../cicd/5-build-publish.md)

## 3. ความลับตอน build

สมมติต้องใช้ token ดึง library จากคลังส่วนตัว วิธีที่ดูปกติแต่ผิด

```dockerfile
ARG TOKEN
RUN echo using $TOKEN >/dev/null
```

```console
$ docker build --build-arg TOKEN=abc123 -t argleak .
$ docker history --no-trunc argleak --format '{{.CreatedBy}}' | head -2
RUN |1 TOKEN=abc123 /bin/sh -c echo using $TOKEN >/dev/null # buildkit
ARG TOKEN=abc123
```

ใครได้ image ไปก็อ่านได้ด้วยคำสั่งเดียว ทำอีกแบบที่คนคิดว่าปลอดภัย คือคัดลอกเข้าไปแล้วลบ

```dockerfile
COPY key.txt /key.txt
RUN rm /key.txt
```

```console
$ docker run --rm leak ls /key.txt
ls: /key.txt: No such file or directory
$ docker save leak | tar x -C x
$ tar xzOf x/blobs/sha256/5e1d1244f354... key.txt
TOKEN=abc123
```

ใน container ไม่เห็นไฟล์ แต่แตก image ออกมาแล้วอยู่ครบใน layer ก่อนหน้า ทางที่ถูกคือ **secret mount**

```dockerfile
FROM alpine
RUN --mount=type=secret,id=token sh -c "wc -c < /run/secrets/token"
RUN ls -la /run/secrets; true
```

```console
$ docker build --progress=plain --secret id=token,src=key.txt .
#5 [stage-0 2/3] RUN --mount=type=secret,id=token sh -c "wc -c < /run/secrets/token"
#5 0.134 13
#6 [stage-0 3/3] RUN ls -la /run/secrets; true
#6 0.163 ls: /run/secrets: No such file or directory
```

ขั้นแรกอ่านได้ 13 byte ขั้นถัดไปหายไปแล้ว ไม่เคยถูกเขียนลง layer ถ้าเครื่องมือต้องการตัวแปรแทนไฟล์

```dockerfile
RUN --mount=type=secret,id=token,env=NPM_TOKEN npm ci
```

- มีแค่ตอน build ส่วนความลับตอนรันเป็นอีกเรื่อง ([ตอน 4.5](5-compose.md#10-ความลับ))
- คำสั่งของเราต้องไม่เขียนค่าลงไฟล์เอง เช่น `echo $NPM_TOKEN > .npmrc` ก็หลุดอยู่ดี
- **เปลี่ยน token แล้ว cache ไม่เสีย** ชั้นนั้นไม่ทำใหม่

ถ้าต้องดึงโค้ดจาก Git ส่วนตัว มี `--mount=type=ssh` ใช้ SSH agent ของเราโดยไม่คัดลอก key เข้าไป ([build secrets](https://docs.docker.com/build/building/secrets/))

ถ้าความลับหลุดเข้า image ที่ push ไปแล้ว **ให้ยกเลิก token นั้นทันที** ลบ image ไม่พอ เพราะไม่รู้ว่าใครดึงไปแล้ว

## 4. ARG มีขอบเขต

```dockerfile
ARG V=3
FROM alpine:$V
RUN echo "V=[$V]"
ARG V
RUN echo "V=[$V]"
```

```text
#5 0.137 V=[]
#6 0.140 V=[3]
```

`ARG` ก่อน `FROM` ใช้ได้แค่ในบรรทัด `FROM` จะใช้ใน stage ต้องประกาศซ้ำ (ไม่ต้องใส่ค่า) **ทุก stage** ไม่ประกาศแล้วได้ค่าว่างโดยไม่มี error

วาง `ARG` ที่เปลี่ยนทุก build เช่น หมายเลข commit ไว้ **ท้ายที่สุด** ตั้งแต่จุดที่ประกาศ `RUN` ทุกตัวถัดไปนับค่านั้นเป็นส่วนหนึ่งของคำสั่ง ค่าเปลี่ยน cache ก็เสียหมด แม้คำสั่งไม่ได้ใช้มันเลย

## 5. Shell ที่ซ่อนความผิดพลาด

`RUN` ดูแค่ว่าคำสั่ง **สุดท้าย** สำเร็จไหม

```dockerfile
FROM alpine
RUN false | cat > /x
```

```console
$ docker build -q -f P1 . && echo build-ok
sha256:99ef1fd665fc...
build-ok
```

`false` ล้มเหลวแน่นอน แต่ `cat` สำเร็จ build จึงผ่าน ในงานจริงคือ `curl ... | tar xz` ที่โหลดไม่ได้ แต่ได้ image ไม่ครบมาแทน

```dockerfile
RUN set -o pipefail; false | cat > /x
```

```text
ERROR: failed to build: failed to solve: process "/bin/sh -c set -o pipefail; false | cat > /x" did not complete successfully: exit code: 1
```

`pipefail` ขึ้นกับ shell ของ image `dash` ใน `python:3.13-slim` รู้จักแล้ว แต่ใน Debian รุ่นเก่าไม่รู้จัก ถ้าขึ้น `Illegal option` ให้เปลี่ยน shell ก่อนด้วย `SHELL ["/bin/bash", "-o", "pipefail", "-c"]`

### Heredoc: เขียนหลายบรรทัดโดยไม่ต้อง `&& \`

```dockerfile
# syntax=docker/dockerfile:1
FROM alpine
RUN <<EOF
set -e
echo one > /a
echo two > /b
EOF
COPY <<EOF /etc/app.conf
port=8080
EOF
CMD ["cat", "/a", "/b", "/etc/app.conf"]
```

```console
$ docker run --rm hd
one
two
port=8080
```

อ่านง่ายกว่ามาก แต่ต้องมี `set -e` ไม่อย่างนั้นบรรทัดกลางพังแล้วทำต่อเหมือน script ทั่วไป บรรทัด `# syntax=` บอกให้ใช้รูปแบบ Dockerfile รุ่นใหม่ ต้องอยู่บรรทัดแรก

## 6. แม่แบบตามภาษา

### Go

[`labs/docker/go/Dockerfile`](../../labs/docker/go/Dockerfile)

```dockerfile
FROM --platform=$BUILDPLATFORM golang:1.27-alpine AS build
WORKDIR /src
COPY go.mod ./
COPY main.go ./
ARG TARGETOS TARGETARCH
RUN --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build -trimpath -ldflags="-s -w" -o /out/hello .

FROM scratch
COPY --from=build /out/hello /hello
USER 10001
EXPOSE 8080
ENTRYPOINT ["/hello"]
```

- `CGO_ENABLED=0` ให้ได้ไฟล์ที่ไม่พึ่ง library ของระบบ ถ้าไม่ใส่แล้วนำไปวางใน `scratch` อาจขึ้น `no such file or directory` ทั้งที่ไฟล์อยู่ตรงนั้น เพราะสิ่งที่หาไม่เจอคือ library ของมัน
- `-ldflags="-s -w"` ตัดข้อมูล debug ออก ไฟล์เล็กลง
- แอปที่เรียก HTTPS ต้องเพิ่ม `COPY --from=build /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/`

### Node

[`labs/docker/node/Dockerfile`](../../labs/docker/node/Dockerfile)

```dockerfile
FROM node:24-slim AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN --mount=type=cache,target=/root/.npm npm ci --omit=dev

FROM node:24-slim
ENV NODE_ENV=production
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY server.js ./
USER 1000
EXPOSE 8080
CMD ["node", "server.js"]
```

- `npm ci` ติดตั้งตาม lock file เป๊ะและพังถ้าไม่ตรงกัน ส่วน `npm install` อาจเปลี่ยนเวอร์ชันให้เอง
- ใช้ `node server.js` ไม่ใช่ `npm start` เพราะ npm จะมาคั่นกลางรับสัญญาณแทน
- Node ที่เป็น PID 1 ต้องเขียนรับ `SIGTERM` เอง ดู [`server.js`](../../labs/docker/node/server.js)

### เว็บ static เช่น React

```dockerfile
FROM node:24-slim AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

FROM nginxinc/nginx-unprivileged:alpine
COPY --from=build /app/dist /usr/share/nginx/html
```

image สุดท้ายไม่มี Node มีแค่ไฟล์เว็บกับ nginx ที่ไม่รันเป็น root และฟังที่ 8080 ตัวอย่างนี้ **ยังไม่ได้ทดสอบ** ในบทนี้ ค่าอย่าง `VITE_API_URL` ถูกฝังลงไฟล์ตั้งแต่ตอน build เปลี่ยนด้วย `-e` ตอนเปิดไม่ได้

## 7. Image หลาย CPU

container ใช้ kernel และ CPU ของเครื่องแม่ตรง ๆ โปรแกรมจึงต้องตรงกับชนิด CPU Mac ชิป Apple เป็น `arm64` ส่วน server ส่วนใหญ่เป็น `amd64` ผิดคู่แล้วได้

```console
$ docker run --rm --platform linux/arm64 alpine uname -m
exec /bin/uname: exec format error
```

build ทีเดียวได้ทั้งสองแบบ

```bash
docker build --platform linux/amd64,linux/arm64 -t g:both .
```

```console
$ docker image ls --tree g:both
IMAGE                ID             DISK USAGE   CONTENT SIZE
g:both               08354a17de5c       10.7MB         4.82MB
├─ linux/amd64       bf8c3240b946       8.38MB         2.52MB
└─ linux/arm64       8c11656f39b0        2.3MB          2.3MB
```

ชื่อเดียวแต่ข้างในเป็นสารบัญชี้ไปสอง image ตอน `docker pull` เครื่องไหนดึง ได้ตัวที่ตรงกับเครื่องนั้น Docker Engine 29 ที่ติดตั้งใหม่ทำแบบนี้ในเครื่องได้เลย รุ่นเก่าหรือเครื่องที่อัปเกรดมาอาจต้องสร้าง builder เพิ่มและ `--push` ขึ้น registry ตรง ๆ ([multi-platform](https://docs.docker.com/build/building/multi-platform/))

| วิธี | ทำอย่างไร | ความเร็ว |
|---|---|---|
| **จำลอง CPU** (QEMU) | ไม่ต้องแก้ Dockerfile | ช้ามากตอน compile |
| **Cross-compile** | compiler ของเครื่องเราสร้างไฟล์ของอีก CPU | เร็ว |
| **เครื่องจริงแต่ละแบบ** | runner ARM กับ x86 แล้วรวมกัน | เร็ว ตั้งค่ามากกว่า |

Dockerfile ของ Go ข้างบนเป็น cross-compile อ่านสองบรรทัดนี้ให้เข้าใจ

- `FROM --platform=$BUILDPLATFORM` ให้ stage build รันบน CPU **ของเครื่องเรา** เสมอ จึงไม่ต้องจำลอง
- `GOARCH=$TARGETARCH` สั่ง Go สร้างไฟล์ของ CPU **ปลายทาง**

log ยืนยันว่าเครื่อง amd64 สร้างไฟล์ arm64 ได้ใน 8.8 วินาที

```text
#11 [linux/amd64->arm64 build 5/5] RUN ... GOOS=linux GOARCH=arm64 go build ...
#11 DONE 8.8s
```

## 8. ให้ build ซ้ำแล้วได้ของเดิม

Dockerfile เดิม โค้ดเดิม แต่ build เดือนหน้าอาจได้ผลต่าง เพราะ `python:3.13-slim` ชี้ไปของใหม่แล้ว ตรึงได้สามระดับ

1. ระบุเวอร์ชัน base image
2. ใช้ lock file ของภาษา
3. ตรึง digest: `FROM python:3.13-slim@sha256:...`

ระดับ 3 แน่นอนที่สุด แต่มีราคา คือ **ไม่ได้รับ security patch เองอีกต่อไป** ต้องมีคนคอยอัปเดต ให้ Dependabot เปิด PR ให้

```yaml
# .github/dependabot.yml
version: 2
updates:
  - package-ecosystem: docker
    directory: /
    schedule:
      interval: weekly
```

## 9. Build พัง หาสาเหตุอย่างไร

อ่าน error จาก **ล่างขึ้นบน** บรรทัดสุดท้ายบอกว่าขั้นไหน แต่เหตุผลจริงอยู่ในกรอบเหนือมัน

```text
 > [2/2] RUN apk add --no-cache nosuchpkg:
0.385 ERROR: unable to select packages:
0.385   nosuchpkg (no such package):
------
Dockerfile:2
--------------------
   1 |     FROM alpine
   2 | >>> RUN apk add --no-cache nosuchpkg
--------------------
ERROR: failed to build: failed to solve: process "/bin/sh -c apk add --no-cache nosuchpkg" did not complete successfully: exit code: 1
```

`exit code: 1` ไม่บอกอะไร บรรทัด `no such package` ต่างหากคือคำตอบ

```bash
docker build --progress=plain .           # เห็นทุกบรรทัด ไม่ยุบ
docker build --no-cache-filter build .    # ทำ stage ชื่อ build ใหม่ stage เดียว
docker build --target build -t dbg .      # หยุดก่อนถึงจุดที่พัง
docker run --rm -it dbg sh                # แล้วเข้าไปพิมพ์คำสั่งที่พังเอง
```

สองบรรทัดท้ายเป็นท่าที่เร็วที่สุด ถ้าจุดที่พังอยู่กลาง stage ให้ comment ตั้งแต่บรรทัดนั้นลงไปก่อน

| อาการ | สาเหตุที่พบบ่อย |
|---|---|
| `"/x": not found` จาก `COPY` | ไฟล์อยู่นอก context, ถูก `.dockerignore`, หรือชื่อตัวเล็กตัวใหญ่ไม่ตรง (Mac ไม่สนใจ แต่ Linux สนใจ) |
| `exec ./start.sh: no such file or directory` ทั้งที่มีไฟล์ | ขึ้นบรรทัดแบบ Windows (CRLF) หรือไม่มี shell ตามบรรทัดแรกของ script |
| `exec format error` | CPU ไม่ตรง หรือ script ไม่มีบรรทัด `#!/bin/sh` |
| `permission denied` ตอนรัน script | ไม่มีสิทธิ์รัน ใช้ `COPY --chmod=755` |
| `transferring context` นาน | ไม่มี `.dockerignore` |
| cache ไม่เคยติด | มีไฟล์ที่เปลี่ยนเองใน context หรือ `ARG` ที่เปลี่ยนทุกครั้งอยู่ตอนต้น |
| ผ่านในเครื่อง ไม่ผ่านใน CI | พึ่ง cache เก่าหรือไฟล์ที่ไม่ได้ commit ลอง `--no-cache` ใน clone ใหม่ |

## แบบฝึก

1. ใส่ cache mount ให้ Dockerfile ของตัวเอง เพิ่ม library หนึ่งตัว แล้ววัดเวลาก่อนหลัง
2. ทำความลับหลุดทั้งสองวิธีในหัวข้อ 3 กู้ออกมาให้ได้ แล้วแก้ด้วย secret mount
3. เพิ่ม stage `test` ให้ `demo` แล้วให้ `docker build --target test .` พังเมื่อ test ไม่ผ่าน
4. build Go สำหรับสอง CPU แล้วรันตัวที่ไม่ตรงกับเครื่อง อ่าน error
5. **ทำให้พัง:** เขียน `curl https://nope.invalid/x | tar xz` ใน `RUN` แบบไม่มี `pipefail` กับมี เทียบผล
6. **โจทย์ซ่อม:** [drill ข้อ 1 และ 6](../../labs/docker/drills)

## เช็กความเข้าใจ

1. cache mount ต่างจาก layer cache อย่างไร
2. ลบไฟล์ความลับใน `RUN` ถัดไปแล้วทำไมยังหลุด
3. ประกาศ `ARG V=3` บรรทัดแรก แต่ `$V` ใน `RUN` ว่าง เพราะอะไร
4. CI ใช้ cache mount แล้วไม่เร็วขึ้น เพราะอะไร
5. ตรึง digest แล้วต้องทำอะไรต่อ

<details><summary>เฉลย</summary>

1. layer cache ข้ามทั้งขั้นเมื่อไม่มีอะไรเปลี่ยน cache mount ช่วยตอนที่ขั้นนั้นต้องทำใหม่
2. ไฟล์อยู่ใน layer ก่อนหน้า ซึ่งแก้ไม่ได้
3. `ARG` ก่อน `FROM` อยู่นอก stage ต้องประกาศซ้ำข้างใน
4. runner เป็นเครื่องใหม่ทุกครั้ง ต้องฝาก layer cache ไว้ข้างนอก
5. ให้เครื่องมืออัปเดต digest เป็นระยะ ไม่อย่างนั้นไม่ได้รับ security patch
</details>

## อ่านต่อ

[Optimize cache](https://docs.docker.com/build/cache/optimize/) · [Build secrets](https://docs.docker.com/build/building/secrets/) · [Variables](https://docs.docker.com/build/building/variables/) · [Multi-platform](https://docs.docker.com/build/building/multi-platform/)

[← 4.5](5-compose.md) · [ถัดไป: 4.7 Registry และความปลอดภัย →](7-registry-security.md)
