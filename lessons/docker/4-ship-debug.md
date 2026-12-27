# 4.4 Registry, ความปลอดภัย และการแก้ปัญหา

**จบตอนนี้ทำได้:** ส่ง image ให้เครื่องอื่นใช้ เลือก tag ถูกวิธี และหาสาเหตุเมื่อ container พัง

## ชื่อเต็มของ image

```text
ghcr.io/myname/demo:1.4.2
└──┬──┘ └──┬──┘└─┬┘ └─┬─┘
registry  เจ้าของ ชื่อ  tag
```

ถ้าไม่ใส่ registry จะหมายถึง Docker Hub ถ้าไม่ใส่ tag จะหมายถึง `latest`

## Tag กับ digest

- **Tag** คือป้ายชื่อ ย้ายได้ `python:3.13-slim` วันนี้กับเดือนหน้าอาจเป็นคนละ image
- **Digest** คือ `sha256:...` ที่คำนวณจากเนื้อหา ไม่มีวันเปลี่ยน

`latest` **ไม่ได้แปลว่าใหม่ล่าสุด** เป็นแค่ชื่อที่ใช้เมื่อไม่ได้ระบุ อย่าใช้กับระบบจริง เพราะบอกไม่ได้ว่ารันอะไรอยู่ และย้อนกลับไม่ถูกตัว

| ป้าย | ตัวอย่าง | ใช้เมื่อ |
|---|---|---|
| Commit SHA | `demo:76de162...` | ทุก build จาก CI ย้อนถึงโค้ดได้ทันที **แนะนำ** |
| Semantic version | `demo:1.4.2` | ปล่อยให้คนอื่นใช้ |
| Digest | `demo@sha256:...` | ต้องการความแน่นอนสูงสุด |

**Semantic version** คือ `major.minor.patch` เพิ่ม major เมื่อของเดิมใช้ไม่ได้, minor เมื่อเพิ่มความสามารถ, patch เมื่อแก้บั๊ก

## Push และ pull

ลองกับ registry ในเครื่องก่อน ไม่ต้องสมัครอะไร

```bash
docker run -d --name registry -p 127.0.0.1:5000:5000 registry:2
docker tag demo:1.0.0 localhost:5000/demo:1.0.0
docker push localhost:5000/demo:1.0.0
docker pull localhost:5000/demo:1.0.0
```

`docker tag` ไม่ได้ทำสำเนา แค่เพิ่มชื่ออีกชื่อให้ image เดิม

**GitHub Container Registry (GHCR)** ใช้ชื่อขึ้นต้น `ghcr.io/` ([GitHub](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry))

- ใน GitHub Actions ใช้ `GITHUB_TOKEN` ที่มีให้อยู่แล้ว (บท 5)
- จากเครื่องตัวเอง ต้องใช้ personal access token แบบ classic ที่มีสิทธิ์ `write:packages`
- image ใหม่เป็น **private** เครื่องที่จะ pull ต้อง login หรือเราต้องเปลี่ยนเป็น public เอง

```bash
echo "$MY_TOKEN" | docker login ghcr.io -u <ชื่อผู้ใช้> --password-stdin
```

ใช้ `--password-stdin` เพื่อไม่ให้รหัสค้างในประวัติคำสั่ง

**CPU คนละแบบ:** image ที่ build บน Mac ชิป Apple (arm64) อาจรันบน server ทั่วไป (amd64) ไม่ได้ จะขึ้น `exec format error` ให้ build ใน CI หรือระบุ `--platform linux/amd64`

## Checklist ความปลอดภัย

- [ ] ไม่รันเป็น root (`USER`)
- [ ] ไม่มีความลับใน image
- [ ] base image มาจากแหล่งที่เชื่อถือได้ และระบุเวอร์ชัน
- [ ] build ใหม่เป็นระยะเพื่อรับ security patch แม้โค้ดไม่เปลี่ยน
- [ ] สแกนช่องโหว่ เช่น `docker scout cves demo:1.0.0` หรือ Trivy (อ่าน [บท 11](../11-devsecops.md) ก่อนเลือกเวอร์ชัน Trivy)
- [ ] เปิด port เท่าที่จำเป็น
- [ ] ไม่ใช้ `--privileged` และไม่ mount `/var/run/docker.sock` ถ้าไม่จำเป็นจริง ทั้งสองอย่างแทบเท่ากับให้สิทธิ์ root ของเครื่องแม่

รันให้เข้มขึ้นได้อีก แอป `demo` รองรับชุดนี้:

```bash
docker run --rm --read-only --cap-drop ALL --security-opt no-new-privileges \
  -p 127.0.0.1:8081:8080 demo:1.0.0
```

| ตัวเลือก | ความหมาย |
|---|---|
| `--read-only` | เขียนไฟล์ในระบบไฟล์ของ container ไม่ได้ |
| `--cap-drop ALL` | ถอดสิทธิ์พิเศษของ Linux ทั้งหมด |
| `no-new-privileges` | ห้ามโปรแกรมข้างในเพิ่มสิทธิ์ให้ตัวเอง |

## วิธีไล่ปัญหา 5 ขั้น

```bash
docker ps --all                    # 1. ยังเปิดอยู่ไหม exit code เท่าไร
docker logs <ชื่อ>                  # 2. แอปบอกอะไร
docker inspect <ชื่อ>               # 3. ตั้งค่าตรงที่คิดไหม
docker exec -it <ชื่อ> sh           # 4. เข้าไปดูข้างใน
docker run --rm -it --entrypoint sh <image>   # 5. เปิดไม่ติดเลย ให้เปิด shell แทนแอป
```

### Exit code บอกอะไร

| Code | ความหมาย | ตรวจอะไรต่อ |
|---|---|---|
| `0` | จบตามปกติ | แอปควรทำงานค้างไว้หรือเปล่า |
| `1` | แอปเกิด error เอง | `docker logs` |
| `126` | เจอไฟล์แต่รันไม่ได้ | สิทธิ์ `chmod +x` |
| `127` | หาคำสั่งไม่เจอ | พิมพ์ผิด หรือไม่ได้ติดตั้ง |
| `137` | ถูก SIGKILL | memory เกิน หรือปิดไม่ทันตอน `stop` |
| `143` | ถูก SIGTERM | มีคนสั่งหยุดตามปกติ |

แยกสาเหตุของ 137 ด้วยคำสั่งนี้ `true` คือ memory เกิน

```bash
docker inspect <ชื่อ> --format '{{.State.OOMKilled}}'
```

### อาการที่พบบ่อย

| อาการ | สาเหตุที่พบบ่อย |
|---|---|
| `port is already allocated` | มีโปรแกรมอื่นใช้ port นี้ เปลี่ยนเลขหน้า |
| เปิดอยู่แต่เข้าเว็บไม่ได้ | แอปฟังที่ `127.0.0.1`, ลืม `-p`, สลับเลข port |
| แอปต่อ database ไม่ได้ | ใช้ `localhost`, อยู่คนละ network, database ยังไม่พร้อม |
| `permission denied` ตอนเขียนไฟล์ | ผู้ใช้ใน container ไม่มีสิทธิ์ในโฟลเดอร์ที่ mount |
| แก้โค้ดแล้วไม่เปลี่ยน | ลืม build ใหม่ หรือยังรัน container เดิม |
| `no space left on device` | `docker system df` แล้วเก็บกวาด |
| `COPY failed` หรือ `not found` | ไฟล์อยู่นอก build context หรือถูก `.dockerignore` กัน |
| หยุดช้า 10 วินาทีทุกครั้ง | แอปไม่ได้รับ SIGTERM ใช้ `CMD` แบบวงเล็บเหลี่ยม |

## Lab

1. push `demo` ไป registry ในเครื่อง ลบ image ในเครื่อง แล้ว pull กลับมารัน
2. หา digest ด้วย `docker images --digests` แล้วรันด้วย digest แทน tag
3. **ทำให้พังให้ครบ** จดคำสั่งที่ใช้หาสาเหตุทุกข้อ
   - memory เกิน: `docker run --name oom --memory 20m python:3.13-slim python -c "x=bytearray(200*1024*1024)"`
   - คำสั่งไม่มี: `docker run --rm python:3.13-slim nope`
   - รันไม่ได้: `docker run --rm python:3.13-slim /etc/passwd`
4. พิสูจน์ว่าความลับที่ลบแล้วยังอยู่: `COPY` ไฟล์เข้าไป `RUN rm` ทิ้ง แล้วแตก `docker save` หาไฟล์นั้น

## เช็กความเข้าใจ

1. ทำไมใช้ commit SHA เป็น tag ดีกว่า `latest`
2. container ขึ้น exit code 137 จะแยกสาเหตุอย่างไร
3. `docker logs` ว่างเปล่าและ container ปิดทันที จะทำอะไรต่อ

<details><summary>เฉลย</summary>

1. รู้ว่ารันโค้ดชุดไหน และย้อนกลับไปตัวเดิมได้แน่นอน
2. ดู `OOMKilled` ถ้า `true` คือ memory เกิน ถ้า `false` มักมาจากการถูกบังคับปิดหลัง stop
3. ดู exit code จาก `docker ps -a` แล้วเปิด shell แทนแอปด้วย `--entrypoint sh` เพื่อลองรันคำสั่งเอง
</details>

[← 4.3](3-compose.md) · [สอบจบบท 4](../04-containers.md#สอบจบบท) · [ถัดไป: บท 5 CI/CD →](../05-cicd.md)
