# 4.7 Network และ storage เชิงลึก

**จบตอนนี้ทำได้:** ออกแบบ network ให้ database เข้าถึงได้เฉพาะแอป หาสาเหตุที่ container คุยกันไม่ได้ แก้ปัญหาสิทธิ์ไฟล์ และสำรองข้อมูลใน volume

## Network ของ Docker มีกี่แบบ

| แบบ | ทำงานอย่างไร | ใช้เมื่อ |
|---|---|---|
| **bridge ที่สร้างเอง** | วงเครือข่ายส่วนตัวในเครื่อง เรียกกันด้วยชื่อได้ | **เกือบทุกกรณี** Compose สร้างให้เอง |
| bridge เริ่มต้น | เหมือนกัน แต่เรียกด้วยชื่อไม่ได้ และทุก container ปนกัน | เลี่ยง |
| `host` | ใช้ network ของเครื่องแม่ตรง ๆ ไม่มีการกั้น | เครื่องมือดู network |
| `none` | ไม่มี network เลย | งานที่ไม่ควรออกเน็ต |
| `overlay` | เชื่อมหลายเครื่อง | Docker Swarm |

([Docker: bridge driver](https://docs.docker.com/engine/network/drivers/bridge/))

## request เดินทางอย่างไร

```mermaid
flowchart LR
  A[Browser] -->|localhost:8080| B[เครื่องแม่]
  B -->|แปลงปลายทางเป็น 172.19.0.2:80| C[bridge]
  C --> D[container web]
  D -->|ชื่อ db| E[DNS 127.0.0.11]
  E -->|172.19.0.3| D
  D --> F[container db]
```

- **ขาเข้า** `-p` สร้างกฎแปลงที่อยู่ (NAT) บนเครื่องแม่
- **ชื่อ** Docker มี DNS ของตัวเองที่ `127.0.0.11` ในทุก network ที่สร้างเอง
- **IP เปลี่ยนได้ทุกครั้งที่เปิดใหม่** จึงห้ามจดไว้ใน config ให้ใช้ชื่อเสมอ

ชื่อเดียวชี้ไปหลาย container ได้ เรียกว่า **alias** DNS จะตอบหลาย IP เป็นการกระจายงานแบบง่าย ๆ

```bash
docker network create mynet
docker run -d --network mynet --network-alias web nginx:alpine
docker run -d --network mynet --network-alias web nginx:alpine
docker run --rm --network mynet alpine nslookup web      # ได้ 2 IP
```

## แยกวงให้ปลอดภัย

container ต่าง network กันคุยกันไม่ได้ และหาชื่อกันไม่เจอ ใช้ข้อนี้กั้น database ออกจากหน้าเว็บ

```yaml
services:
  proxy:
    image: nginx:alpine
    ports: ["127.0.0.1:8080:80"]
    networks: [front]
  app:
    image: demo:1.0.0
    networks: [front, back]
  db:
    image: redis:8-alpine
    networks: [back]

networks:
  front:
  back:
    internal: true
```

- `proxy` ถูกเจาะก็ยังไปไม่ถึง `db`
- `internal: true` ทำให้ใน `back` ออกอินเทอร์เน็ตไม่ได้
- `app` อยู่สองวง จึงเป็นตัวเดียวที่คุยได้ทั้งสองฝั่ง

## ไล่ปัญหา "คุยกันไม่ได้"

ถามทีละชั้น เจอข้อไหนไม่ผ่านให้หยุดแก้ตรงนั้น

```bash
# 1. อยู่ network เดียวกันไหม
docker inspect app --format '{{json .NetworkSettings.Networks}}'
# 2. หาชื่อเจอไหม
docker run --rm --network <network> alpine nslookup db
# 3. ปลายทางฟังอยู่ไหม และฟังที่ 0.0.0.0 หรือเปล่า
docker run --rm --network container:db alpine netstat -ltn
# 4. เรียกได้ไหม
docker run --rm --network <network> alpine wget -qO- -T 3 http://web
```

`--network container:<ชื่อ>` คือ **เข้าไปใช้ network เดียวกับ container นั้น** จึงใช้เครื่องมือจาก image อื่นดูแอปที่ไม่มี shell ได้ เป็นท่าที่ได้ใช้บ่อยมากกับ distroless และ Kubernetes ก็ใช้แนวคิดเดียวกัน

| error | แปลว่า | ตรวจ |
|---|---|---|
| `bad address`, `name not resolved` | หาชื่อไม่เจอ | network เดียวกันไหม สะกดถูกไหม ตัวนั้นเปิดอยู่ไหม |
| `connection refused` | ไปถึงแล้ว แต่ไม่มีใครฟัง port นี้ | port, แอปฟังที่ `127.0.0.1`, แอปยังไม่พร้อม |
| `timeout` | ส่งไปแล้วเงียบ | firewall, network `internal` |
| `network unreachable` | ไม่มีทางไป | network `internal` หรือ `none` |

`refused` กับ `timeout` ต่างกันมาก ตัวแรกแปลว่า network ใช้ได้แล้ว ให้ไปดูที่แอป

## สิทธิ์ไฟล์: ปัญหาที่เจอบ่อยที่สุดของ volume

Linux ดูสิทธิ์จาก **เลขผู้ใช้ (UID)** ไม่ใช่ชื่อ container กับเครื่องแม่ใช้เลขชุดเดียวกัน

**กรณี 1: bind mount** container รันเป็น 10001 แต่โฟลเดอร์เป็นของ UID 1000 จึงเขียนไม่ได้

```bash
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD/out:/out" alpine touch /out/file
```

ไฟล์ที่ได้เป็นของเรา ถ้าไม่ใส่ `--user` ไฟล์จะเป็นของ root และเราลบเองไม่ได้

**กรณี 2: volume ใหม่** เจ้าของเป็น root ตั้งแต่แรก แอปที่ไม่ใช่ root จึงเขียนไม่ได้ ให้สร้างโฟลเดอร์ใน image ก่อน **volume ที่ยังว่างจะรับเจ้าของและไฟล์จากโฟลเดอร์นั้นมา**

```dockerfile
RUN mkdir /data && chown 10001 /data
USER 10001
```

ทำได้เฉพาะตอน volume ยังว่าง ถ้าสร้างไปแล้วต้องแก้เจ้าของครั้งหนึ่ง

```bash
docker run --rm -v mydata:/data alpine chown -R 10001 /data
```

อย่าแก้ด้วย `chmod 777` เพราะทุกคนบนเครื่องจะเขียนได้

Docker Desktop บน Mac และ Windows แปลงเจ้าของไฟล์ให้ จึงมักไม่เจอปัญหานี้จนขึ้น server จริง

## Bind mount บังไฟล์เดิม

mount ทับโฟลเดอร์ไหน ของเดิมใน image ที่โฟลเดอร์นั้นจะ **ถูกบังจนมองไม่เห็น** อาการที่พบบ่อยคือ mount โค้ดทับ `/app` แล้ว `node_modules` หาย แก้โดยวาง volume ซ้อนไว้เฉพาะโฟลเดอร์นั้น

```yaml
volumes:
  - .:/app
  - /app/node_modules
```

## สำรองและกู้ volume

เปิด container ชั่วคราวที่เห็นทั้ง volume และโฟลเดอร์ของเรา

```bash
# สำรอง
docker run --rm -v mydata:/data:ro -v "$PWD":/backup alpine \
  tar czf /backup/mydata.tgz -C /data .

# กู้เข้า volume ใหม่
docker volume create mydata-restored
docker run --rm -v mydata-restored:/data -v "$PWD":/backup:ro alpine \
  tar xzf /backup/mydata.tgz -C /data
```

**database ที่เปิดอยู่ห้ามสำรองแบบนี้** ไฟล์อาจถูกเขียนค้างครึ่งทาง ให้หยุดก่อน หรือใช้เครื่องมือของมันเอง เช่น `pg_dump` หรือ `redis-cli --rdb`

Backup ที่ไม่เคยลองกู้ ยังนับว่าไม่มี backup

## Lab

1. เขียน Compose สามชั้นตามตัวอย่าง พิสูจน์ว่า `proxy` ไปไม่ถึง `db` แต่ `app` ไปถึง
2. เปิดแอป Go จากตอน 4.6 ที่ไม่มี shell แล้วตรวจ port ด้วย `--network container:`
3. สำรอง volume ของ `demo` ลบทิ้งด้วย `down --volumes` แล้วกู้จนลิงก์เดิมเปิดได้ อย่าลืมหยุด Redis ก่อนสำรอง
4. **โจทย์ซ่อม:** ทำ [drill ข้อ 2, 4 และ 5](../../labs/docker/drills)

## เช็กความเข้าใจ

1. ได้ `connection refused` จากแอปไป database ควรดูอะไรก่อน
2. ทำไมไม่ควรใส่ IP ของ container ใน config
3. volume ใหม่เขียนไม่ได้เพราะเป็นของ root แก้อย่างไรให้ถูกที่

<details><summary>เฉลย</summary>

1. network ใช้ได้แล้ว ให้ดูว่า database เปิดและพร้อมหรือยัง port ถูกไหม และฟังที่ `0.0.0.0` หรือไม่
2. IP เปลี่ยนเมื่อสร้างใหม่ ส่วนชื่อคงเดิม
3. สร้างโฟลเดอร์และตั้งเจ้าของใน Dockerfile ก่อน `USER` แล้วใช้ volume ที่ยังว่าง
</details>

[← 4.6](6-advanced-build.md) · [ถัดไป: 4.8 Docker บนระบบจริง →](8-production.md)
