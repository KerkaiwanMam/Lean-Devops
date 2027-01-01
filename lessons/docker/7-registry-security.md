# 4.7 Registry และความปลอดภัย

**จบตอนนี้ทำได้:** ส่ง image ให้เครื่องอื่น ตั้ง tag ที่ย้อนกลับได้ รู้ว่าอะไรใน Docker เทียบเท่าการให้สิทธิ์ root และปิดช่องที่ไม่ต้องใช้

**เวลา:** ประมาณ 2 ชั่วโมงรวมแบบฝึก · **ต้องรู้ก่อน:** [4.2](2-build.md)

## ส่วนที่ 1: Registry

### 1. ชื่อเต็มของ image

image ที่ build แล้วอยู่ในเครื่องเราเท่านั้น จะให้ server ใช้ต้องฝากไว้ที่ **registry** ก่อน เทียบกับโค้ด registry คือ GitHub ของ image

```text
ghcr.io/myname/demo:1.4.2
└──┬──┘ └──┬──┘└─┬┘ └─┬─┘
registry  เจ้าของ ชื่อ  tag
```

**ที่อยู่ปลายทางเป็นส่วนหนึ่งของชื่อ** `docker push` ไม่มีตัวเลือกบอกว่าส่งไปไหน มันดูจากชื่อ ถ้าไม่ใส่ registry จะหมายถึง Docker Hub จึงเกิด error นี้เมื่อเผลอ push ชื่อสั้น

```text
$ docker push shopweb:1
The push refers to repository [docker.io/library/shopweb]
```

`library/` คือพื้นที่ของ image ทางการ เราไม่มีสิทธิ์เขียน ต้องตั้งชื่อใหม่ให้ครบก่อน

### 2. ลอง push โดยไม่ต้องสมัครอะไร

registry เป็นแค่โปรแกรมหนึ่ง เปิดในเครื่องเองได้

```console
$ docker run -d --name reg -p 127.0.0.1:5000:5000 registry:2
$ docker tag m:2 127.0.0.1:5000/shop/web:1.0.0
$ docker push 127.0.0.1:5000/shop/web:1.0.0
The push refers to repository [127.0.0.1:5000/shop/web]
44740977dfa3: Pushed
6ca0d825eb0b: Pushed
...
1.0.0: digest: sha256:649954904c37c61003bd74bbe60b3523a2e44a2c347b0b6da67c330155ff2f7d size: 856
```

`docker tag` ไม่ได้ทำสำเนา แค่แปะชื่อเพิ่มให้ image เดิม push อีกชื่อหนึ่ง

```console
$ docker tag m:2 127.0.0.1:5000/shop/web:1.0
$ docker push 127.0.0.1:5000/shop/web:1.0
6ca0d825eb0b: Layer already exists
2802ad7508a1: Layer already exists
...
1.0: digest: sha256:649954904c37c61003bd74bbe60b3523a2e44a2c347b0b6da67c330155ff2f7d size: 856
```

ไม่ได้ส่งซ้ำ เพราะ registry มี layer เหล่านั้นแล้ว และ digest **ตรงกัน** สองชื่อชี้ไปของชิ้นเดียว นี่คือเหตุผลที่ deploy ครั้งถัดไปเร็ว ถ้าเรียง Dockerfile ดี จะส่งแค่ชั้นของโค้ดไม่กี่ kB

### 3. Tag ย้ายได้ digest ย้ายไม่ได้

push `t:prod` ที่พิมพ์ `v1` เก็บ digest ไว้ แล้ว push `t:prod` อีกครั้งด้วยเนื้อหาที่พิมพ์ `v2`

```console
$ docker run --rm --pull always 127.0.0.1:5000/t:prod
v2
$ docker run --rm 127.0.0.1:5000/t@sha256:eb78a908c3179fdf9f508c18a66d2b14f32600c39ba330f1b3973ccfc02724ef
v1
```

ชื่อเดิม เนื้อหาใหม่ ไม่มีคำเตือน ส่วน digest คำนวณจากเนื้อหา จึงชี้ของเดิมตลอดไป

`latest` เป็นแค่ tag ธรรมดาที่ Docker เติมให้เมื่อเราไม่ระบุ **ไม่ได้แปลว่าใหม่ที่สุด** และไม่อัปเดตเอง ใช้กับระบบจริงแล้วเจอสามปัญหา คือไม่รู้ว่ารันอะไรอยู่ เครื่องสองเครื่องอาจได้คนละตัว และย้อนกลับไม่ได้เพราะ "ตัวก่อนหน้า" ก็ชื่อ `latest`

| ใช้ | ตัวอย่าง | เมื่อ |
|---|---|---|
| Commit SHA | `demo:76de162` | **ทุก build จาก CI** ย้อนถึงโค้ดได้ทันที |
| Semantic version | `demo:1.4.2` | ปล่อยให้คนอื่นใช้ |
| Digest | `demo@sha256:...` | ต้องการความแน่นอนสูงสุด |

**Semantic version** คือ `major.minor.patch` เพิ่ม major เมื่อของเดิมใช้ไม่ได้, minor เมื่อเพิ่มความสามารถ, patch เมื่อแก้บั๊ก

ตั้ง registry ให้ห้ามเขียนทับ tag ได้ ใน ECR เรียกว่า tag immutability เปิดไว้เป็นเรื่องดี

### 4. GitHub Container Registry

- ชื่อขึ้นต้น `ghcr.io/` และต้องเป็นตัวพิมพ์เล็กทั้งหมด
- ใน GitHub Actions ใช้ `GITHUB_TOKEN` ที่มีให้ ([บท 5.5](../cicd/5-build-publish.md))
- จากเครื่องเรา ใช้ personal access token แบบ classic ที่มีสิทธิ์ `write:packages`
- image ใหม่เป็น **private** server ที่จะดึงต้อง login หรือเราเปลี่ยนเป็น public เอง

```bash
echo "$MY_TOKEN" | docker login ghcr.io -u <ชื่อผู้ใช้> --password-stdin
```

`--password-stdin` กันไม่ให้ token ค้างในประวัติคำสั่งและรายการ process บน Linux ที่ไม่ได้ตั้ง credential helper Docker เก็บรหัสไว้ใน `~/.docker/config.json` แบบ base64 ซึ่ง **ไม่ใช่การเข้ารหัส** ใครอ่านไฟล์ได้ก็ใช้ได้ ([GHCR](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry))

### 5. ส่งไปเครื่องที่ไม่มีเน็ต

```bash
docker save demo:1.0.0 | gzip > demo.tgz
gunzip -c demo.tgz | docker load          # ที่เครื่องปลายทาง
```

## ส่วนที่ 2: ความปลอดภัย

### 6. อะไรกั้น container ไว้ และอะไรไม่กั้น

kernel กั้นด้วยสี่ชั้น (รายละเอียดใน[ตอน 4.8](8-internals.md))

1. **Namespace** มองไม่เห็นของคนอื่น
2. **Cgroup** ใช้ทรัพยากรเกินไม่ได้
3. **Capability** root ในกล่องทำได้ไม่เท่า root จริง
4. **Seccomp** ห้ามเรียกคำสั่งบางตัวของ kernel

ค่าเริ่มต้นนี้ดีพอสมควร ช่องโหว่ส่วนใหญ่ในชีวิตจริงเกิดจาก **เราเปิดเอง** ลองดูว่าเปิดง่ายแค่ไหน

```console
$ docker run --rm -v /:/host alpine cat /host/etc/hostname
vm
```

container เพิ่งอ่านไฟล์ระบบของเครื่องแม่ และเขียนได้ด้วย เพิ่มผู้ใช้ใหม่หรือฝัง SSH key ก็ได้ จึงสรุปได้ว่า **ใครสั่ง `docker` ได้ คนนั้นเป็น root ของเครื่อง** นี่คือที่มาของคำเตือนเรื่องกลุ่ม `docker` ([attack surface](https://docs.docker.com/engine/security/#docker-daemon-attack-surface))

อีกทางที่เจอบ่อยในเครื่องมือ CI และ dashboard

```console
$ docker run --rm -v /var/run/docker.sock:/var/run/docker.sock docker:29-cli docker ps --format '{{.Names}}'
confident_kepler
ro
reg
```

`docker.sock` คือช่องที่ CLI ใช้สั่ง daemon ส่งเข้าไปใน container แปลว่าโปรแกรมข้างในสั่งเปิด container ใหม่ที่ mount `/` ได้ เท่ากับได้ root ของเครื่องแม่ทางอ้อม

| ตัวเลือก | จริง ๆ แล้วคือ |
|---|---|
| `-v /:/host` | ให้ทั้งเครื่อง |
| `-v /var/run/docker.sock:...` | ให้ทั้งเครื่อง ทางอ้อม |
| `--privileged` | คืนทุก capability, เปิดอุปกรณ์ทุกตัว และปิด seccomp |
| `--network host` | เลิกกั้น network |
| `--pid host` | เห็นและยุ่งกับ process ของเครื่องแม่ |

เห็นตัวเลือกเหล่านี้ใน README ของเครื่องมือใด ให้ถามว่าจำเป็นจริงไหม และไว้ใจผู้เขียนเท่ากับ root หรือเปล่า

### 7. ไม่รันเป็น root

```console
$ docker run --rm alpine id -u
0
$ docker run -d --name who alpine sleep 30
$ ps -o user,args -C sleep
USER     COMMAND
root     sleep 30
```

คำสั่งที่สามรันบน **เครื่องแม่** โปรแกรมใน container เป็น root ตัวจริงของเครื่อง แค่ถูกกั้นไว้ ถ้ามีช่องโหว่ให้หลุดออกมาได้ ก็เป็น root ทันที ใส่ `USER 10001` แล้วหลุดออกมาเป็นคนธรรมดา

ทีมที่ต้องการมากกว่านี้มีสองทาง **rootless mode** รัน daemon ทั้งตัวโดยไม่เป็น root และ **userns-remap** แปลง root ในกล่องเป็นเลขอื่นข้างนอก ทั้งสองมีข้อจำกัด ควรอ่าน [rootless](https://docs.docker.com/engine/security/rootless/) ก่อนใช้ และ `userns-remap` ใช้ร่วมกับที่เก็บ image แบบใหม่ของ Docker 29 ไม่ได้

### 8. ถอดสิทธิ์ที่ไม่ใช้

**ระบบไฟล์อ่านอย่างเดียว**

```console
$ docker run --rm --read-only alpine touch /x
touch: /x: Read-only file system
```

คนที่เจาะเข้ามาได้วางไฟล์เพิ่มไม่ได้ แต่แอปส่วนใหญ่ต้องเขียนอะไรบ้าง

```console
$ docker run --rm --read-only nginx:alpine
nginx: [emerg] mkdir() "/var/cache/nginx/client_temp" failed (30: Read-only file system)
```

error บอกตรง ๆ ว่าต้องเปิดที่ไหน เติม `--tmpfs` เฉพาะจุดนั้น ทำซ้ำจนหมด

**Capability** ถอดทั้งหมดแล้วคืนทีละตัว

```console
$ docker run --rm --cap-drop ALL nginx:alpine
nginx: [emerg] chown("/var/cache/nginx/client_temp", 101) failed (1: Operation not permitted)
```

ขาดสิทธิ์ `CHOWN` เติมแล้วลองใหม่ จนได้ชุดที่ nginx ต้องใช้จริง 4 ตัว จากค่าเริ่มต้น 14 ตัว

```console
$ docker run -d --name ro --read-only --tmpfs /var/cache/nginx --tmpfs /run \
    --cap-drop ALL --cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add NET_BIND_SERVICE \
    --security-opt no-new-privileges nginx:alpine
$ docker ps --filter name=ro --format '{{.Names}} {{.Status}}'
ro Up 1 second
```

ถ้าแอปไม่เริ่มจาก root และใช้ port สูงกว่า 1024 มักไม่ต้องคืนสักตัว `demo` เป็นแบบนั้น

```bash
docker run --rm --read-only --cap-drop ALL --security-opt no-new-privileges \
  -p 127.0.0.1:8081:8080 demo:1.0.0
```

`no-new-privileges` ห้ามโปรแกรมข้างในเพิ่มสิทธิ์ให้ตัวเอง เช่นผ่านไฟล์แบบ setuid

ใน Compose

```yaml
services:
  app:
    image: demo:1.0.0
    read_only: true
    tmpfs: [/tmp]
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
```

### 9. ของที่อยู่ใน image

- **เลือกที่มา** ใช้ image ทางการหรือของผู้ผลิตที่ยืนยันตัวแล้ว image ของคนแปลกหน้าคือการรันโปรแกรมของคนแปลกหน้า
- **ยิ่งเล็กยิ่งดี** ไม่ใช่เพื่อประหยัด disk แต่เพื่อลดของที่มีช่องโหว่ได้
- **build ใหม่เป็นระยะ** แม้โค้ดไม่เปลี่ยน ช่องโหว่ถูกค้นพบหลังจาก build เสร็จเสมอ
- **สแกน** ด้วย `docker scout cves demo:1.0.0` หรือ Trivy ([บท 11](../11-devsecops.md))

ผลสแกนมักยาวเป็นร้อยรายการ อย่าพยายามทำให้เป็นศูนย์ ดูตามลำดับ ร้ายแรงไหม → มีเวอร์ชันแก้แล้วไหม → แอปเราเรียกใช้ส่วนนั้นจริงไหม แก้แค่เปลี่ยน base image มักตัดไปได้มากที่สุด

### 10. Checklist

- [ ] `USER` ไม่ใช่ root
- [ ] ไม่มีความลับใน image ตรวจด้วย `docker history --no-trunc`
- [ ] tag ย้อนถึง commit ได้ ไม่ใช้ `latest`
- [ ] publish เฉพาะ port ที่จำเป็น และระบุ `127.0.0.1` เมื่อไม่ต้องให้คนนอก
- [ ] `--cap-drop ALL` และ `no-new-privileges`
- [ ] `--read-only` ถ้าแอปรับได้
- [ ] จำกัด memory และ `--pids-limit`
- [ ] ไม่มี `--privileged` หรือ `docker.sock` ที่ไม่มีเหตุผลเขียนไว้
- [ ] build ใหม่และสแกนเป็นระยะ

## แบบฝึก

1. push แอปของตัวเองขึ้น registry ในเครื่อง ลบ image ทั้งหมด แล้วดึงกลับมารันด้วย digest
2. ทำการทดลอง `v1`/`v2` ในหัวข้อ 3 แล้วเล่าให้เพื่อนฟังว่าทำไมไม่ควร deploy ด้วย `latest`
3. เปิด `redis:8-alpine` ด้วย `--cap-drop ALL` เปิดได้ไหม แล้วดูด้วย `docker top` ว่ารันเป็นผู้ใช้ไหน เทียบกับตอนไม่ถอด
4. ทำให้แอปของตัวเองเปิดได้ด้วย `--read-only` จดว่าเปิดโฟลเดอร์ไหนบ้าง เพราะอะไร
5. **ทำให้พัง:** ในเครื่องทดลองที่ลบทิ้งได้ ใช้ container ที่ mount `/` สร้างไฟล์ใน `/root` ของเครื่องแม่ โดยไม่ใช้ `sudo`

## เช็กความเข้าใจ

1. ทำไม `docker tag` แล้ว push ชื่อที่สองเร็วมาก
2. rollback ไป `latest` ตัวก่อนหน้าทำไม่ได้เพราะอะไร
3. เพื่อนขอเข้ากลุ่ม `docker` บน server แต่ไม่ควรได้ `sudo` ให้ได้ไหม
4. เจอเครื่องมือที่ขอ mount `docker.sock` แบบ `:ro` ปลอดภัยไหม
5. แอปเปิดไม่ติดหลังใส่ `--read-only` ทำอย่างไร

<details><summary>เฉลย</summary>

1. layer มีอยู่แล้ว ส่งแค่ชื่อใหม่
2. ชื่อเดียวกันถูกย้ายไปแล้ว ไม่มีชื่อชี้ตัวเก่า ต้องรู้ digest
3. ไม่ควร เพราะกลุ่ม `docker` เท่ากับ root
4. ไม่ `:ro` กันแค่การแก้ไฟล์ socket ยังส่งคำสั่งผ่านมันได้ครบ
5. อ่าน error หาว่าเขียนที่ไหน เติม `--tmpfs` หรือ volume เฉพาะโฟลเดอร์นั้น
</details>

## อ่านต่อ

[Docker security](https://docs.docker.com/engine/security/) · [Seccomp](https://docs.docker.com/engine/security/seccomp/) · [Rootless](https://docs.docker.com/engine/security/rootless/) · [Protect the daemon socket](https://docs.docker.com/engine/security/protect-access/)

[← 4.6](6-advanced-build.md) · [ถัดไป: 4.8 ข้างใน Docker →](8-internals.md)
