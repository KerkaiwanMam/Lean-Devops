# 4.6 Dockerfile ขั้นสูง

**จบตอนนี้ทำได้:** เขียน Dockerfile ให้แอป Go, Node หรือเว็บ static ได้ ทำให้ build เร็วใน CI และสร้าง image สำหรับหลาย CPU

ตัวอย่างอยู่ใน [`labs/docker`](../../labs/docker) และมี [pipeline](../../.github/workflows/docker-lab.yml) ตรวจว่ารันได้จริง

## ENTRYPOINT กับ CMD ทำงานร่วมกัน

Docker ต่อสองค่านี้เข้าด้วยกัน: **คำสั่งจริง = ENTRYPOINT + CMD**

```dockerfile
FROM alpine
ENTRYPOINT ["echo", "E"]
CMD ["C"]
```

| สั่ง | ผล | เพราะ |
|---|---|---|
| `docker run img` | `E C` | ต่อกันตามปกติ |
| `docker run img X` | `E X` | สิ่งที่พิมพ์ท้ายคำสั่งแทนที่ `CMD` |
| `docker run --entrypoint date img` | วันที่ | แทนที่ `ENTRYPOINT` และ `CMD` เดิมถูกทิ้ง |

- **แอปทั่วไป** ใช้ `CMD` อย่างเดียว เปลี่ยนคำสั่งตอนแก้ปัญหาได้ง่าย
- **image ที่เป็นเครื่องมือ** ใช้ `ENTRYPOINT` เป็นโปรแกรม และ `CMD` เป็นตัวเลือกเริ่มต้น
- **ต้องเตรียมอะไรก่อนเปิด** ใช้ script เป็น `ENTRYPOINT` และต้องจบด้วย `exec "$@"`

```sh
#!/bin/sh
set -e
echo "เตรียมระบบ"
exec "$@"
```

`exec` ให้แอป **แทนที่** shell แอปจึงเป็น PID 1 และได้รับ `SIGTERM` ถ้าลืม shell จะขวางสัญญาณไว้

## คำสั่งที่คนใช้สลับกัน

| | ใช้ | เลี่ยง |
|---|---|---|
| `COPY` กับ `ADD` | `COPY` เป็นหลัก | `ADD` แตกไฟล์ tar และโหลด URL ให้เอง ใช้เมื่อตั้งใจเท่านั้น |
| `COPY` เจ้าของไฟล์ | `COPY --chown=10001 . .` | `COPY` แล้ว `RUN chown -R` ทำให้ไฟล์ซ้ำอีก layer |
| ติดตั้ง package | `update`, `install` และลบ cache ใน `RUN` เดียว | แยกหลาย `RUN` |

```dockerfile
RUN apt-get update \
    && apt-get install --yes --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*
```

## Cache mount: เร็วแม้ layer ต้องทำใหม่

layer cache มีแค่ "ใช้ได้ทั้งขั้น" กับ "ทำใหม่ทั้งขั้น" เพิ่ม library หนึ่งตัวก็ต้องโหลดใหม่หมด **cache mount** คือโฟลเดอร์ที่อยู่ข้ามการ build โหลดเพิ่มเฉพาะของใหม่ และไม่ติดไปกับ image

```dockerfile
RUN --mount=type=cache,target=/root/.cache/pip pip install -r requirements.txt
RUN --mount=type=cache,target=/root/.npm npm ci
RUN --mount=type=cache,target=/root/.cache/go-build go build -o /out/app .
```

ใช้กับ pip ต้อง **ไม่ใส่** `--no-cache-dir` ผลที่วัดกับตัวอย่าง Go หลังแก้โค้ดหนึ่งบรรทัด:

| | เวลา build |
|---|---|
| ไม่มี cache mount | 9.0 วินาที |
| มี cache mount | 1.3 วินาที |

cache mount อยู่ในเครื่องที่ build runner ของ CI เป็นเครื่องใหม่ทุกครั้งจึงเริ่มจากว่างเปล่า ใน CI ให้เก็บ **layer cache** ไว้ข้างนอกแทน ([Docker: GitHub Actions cache](https://docs.docker.com/build/ci/github-actions/cache/))

## แม่แบบตามภาษา

### Go: เหลือไฟล์เดียว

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

- `scratch` คือ image ว่างเปล่า ไม่มีแม้แต่ shell
- `CGO_ENABLED=0` ให้ได้ไฟล์ที่ไม่ต้องพึ่ง library ของระบบ จึงอยู่ใน `scratch` ได้
- ผลที่วัดได้: แบบ stage เดียว **448 MB** แบบนี้ **8 MB**
- ถ้าแอปเรียก HTTPS ต้องคัดลอก `/etc/ssl/certs/ca-certificates.crt` มาด้วย

### Node: แยกติดตั้งออกจากรัน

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

- `npm ci` ติดตั้งตาม lock file เป๊ะ ส่วน `npm install` อาจเปลี่ยนเวอร์ชัน
- ใช้ `node server.js` ไม่ใช่ `npm start` เพื่อให้สัญญาณหยุดถึงแอปโดยตรง
- Node ที่เป็น PID 1 ไม่ปิดเองเมื่อได้ `SIGTERM` ดูวิธีรับใน [`server.js`](../../labs/docker/node/server.js) หรือใช้ `--init`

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

ไม่มี Node ใน image สุดท้าย มีแค่ไฟล์เว็บกับ nginx ที่ไม่รันเป็น root และฟังที่ port 8080 ตัวอย่างนี้ยังไม่ได้ทดสอบ เปลี่ยน `dist` ให้ตรงกับเครื่องมือที่ใช้

## เลือก base image

| แบบ | ขนาด | มี shell | เหมาะกับ |
|---|---|---|---|
| ปกติ เช่น `python:3.13` | ใหญ่ | มี | ขั้น build ที่ต้อง compile |
| `slim` | กลาง | มี | **ค่าเริ่มต้นที่ดี** |
| `alpine` | เล็ก | มี | เครื่องมือเล็ก ๆ ระวังว่าใช้ musl ไม่ใช่ glibc |
| distroless | เล็ก | ไม่มี | production ที่ต้องการลดช่องโหว่ |
| `scratch` | 0 | ไม่มี | โปรแกรมไฟล์เดียว เช่น Go |

image ที่ไม่มี shell ใช้ `docker exec ... sh` ไม่ได้ แก้ปัญหาโดยยืม container อื่นมาดู network เดียวกัน (ตอน 4.7)

## Image หลาย CPU

```bash
docker buildx build --platform linux/amd64,linux/arm64 \
  --tag ghcr.io/<ชื่อ>/app:1.0.0 --push .
```

| วิธี | ทำอย่างไร | ความเร็ว |
|---|---|---|
| **จำลอง CPU** (QEMU) | ไม่ต้องแก้ Dockerfile | ช้า โดยเฉพาะตอน compile |
| **Cross-compile** | ให้ compiler สร้างไฟล์ของ CPU ปลายทาง แบบตัวอย่าง Go | เร็ว |
| **เครื่องจริงแต่ละแบบ** | ใช้ runner ARM และ x86 แล้วรวมกัน | เร็ว แต่ตั้งค่ามากกว่า |

`$BUILDPLATFORM` คือเครื่องที่กำลัง build ส่วน `$TARGETARCH` คือปลายทาง Docker ใส่ค่าให้เอง ([Multi-platform builds](https://docs.docker.com/build/building/multi-platform/))

## ให้ build ซ้ำได้ผลเดิม

ตรึงเป็นลำดับ ยิ่งลงล่างยิ่งแน่นอนแต่ดูแลมากขึ้น

1. ระบุเวอร์ชัน base image อย่าใช้ `latest`
2. ใช้ lock file ของภาษา
3. ตรึง digest: `FROM python:3.13-slim@sha256:...` แล้วให้ Dependabot หรือ Renovate เปิด PR อัปเดต ตรึงแล้วไม่อัปเดตแปลว่าเก็บช่องโหว่ไว้

## ไล่ปัญหาตอน build

```bash
docker build --progress=plain .          # เห็น output ทุกบรรทัด
docker build --no-cache .                # สงสัยว่า cache ทำให้ผลเพี้ยน
docker build --target build -t dbg .     # หยุดที่ stage ชื่อ build
docker run --rm -it dbg sh               # แล้วเข้าไปลองคำสั่งเอง
```

| อาการ | สาเหตุที่พบบ่อย |
|---|---|
| `exec ./start.sh: no such file or directory` ทั้งที่มีไฟล์ | ไฟล์ขึ้นบรรทัดแบบ Windows (CRLF) หรือไม่มี shell ตามบรรทัดแรก |
| `transferring context` นาน | ไม่มี `.dockerignore` |
| cache ไม่เคยติด | มีไฟล์ที่เปลี่ยนทุกครั้งใน `COPY` ขั้นต้น ๆ |
| build ผ่านแต่ใน CI ไม่ผ่าน | พึ่ง cache เก่า หรือไฟล์ที่ไม่ได้ commit |

## Lab

1. build ตัวอย่าง Go และ Node แล้วเทียบขนาดกับแบบ stage เดียวที่เขียนเอง
2. จับเวลา build หลังแก้โค้ดหนึ่งบรรทัด ทั้งแบบมีและไม่มี cache mount
3. เขียน `ENTRYPOINT` script ที่ตรวจว่ามีตัวแปร `REDIS_URL` ก่อนเปิดแอป `demo`
4. build Go เป็น `linux/arm64` แล้วรันบนเครื่อง x86 อ่าน error `exec format error`
5. **โจทย์ซ่อม:** ทำ [drill ข้อ 1, 3 และ 6](../../labs/docker/drills)

## เช็กความเข้าใจ

1. `ENTRYPOINT ["python"]` กับ `CMD ["app.py"]` แล้วสั่ง `docker run img test.py` จะรันอะไร
2. cache mount ต่างจาก layer cache อย่างไร
3. ทำไม entrypoint script ต้องจบด้วย `exec "$@"`

<details><summary>เฉลย</summary>

1. `python test.py`
2. layer cache ข้ามทั้งขั้นเมื่อไม่มีอะไรเปลี่ยน cache mount ช่วยตอนที่ขั้นนั้นต้องทำใหม่ โดยเก็บไฟล์ที่เคยโหลดไว้
3. ให้แอปแทนที่ shell เป็น PID 1 จึงได้รับสัญญาณหยุดและปิดเรียบร้อย
</details>

[← 4.5](5-internals.md) · [ถัดไป: 4.7 Network และ storage เชิงลึก →](7-network-storage.md)
