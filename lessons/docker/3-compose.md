# 4.3 ข้อมูล, network และ Compose

**จบตอนนี้ทำได้:** เปิดแอปพร้อม database ด้วยคำสั่งเดียว และข้อมูลไม่หาย

## เก็บข้อมูลให้อยู่รอด

ไฟล์ที่เขียนใน container หายไปเมื่อลบ container จึงต้องเก็บไว้ข้างนอก มี 3 แบบ

| แบบ | ข้อมูลอยู่ที่ไหน | ใช้เมื่อ |
|---|---|---|
| **Volume** | ที่ที่ Docker ดูแลให้ | แอปเป็นเจ้าของข้อมูล เช่น database |
| **Bind mount** | โฟลเดอร์ในเครื่องเรา | เราเป็นเจ้าของไฟล์และอยากแก้เอง เช่น โค้ดตอนพัฒนา |
| **tmpfs** | memory หายเมื่อหยุด | ไฟล์ชั่วคราวหรือข้อมูลที่ไม่อยากให้ค้าง |

หลักเลือกนี้มาจาก [เอกสาร Docker](https://docs.docker.com/learn/content/keep-data-with-volumes-and-bind-mounts/) ระวังว่า bind mount ให้ container แก้หรือลบไฟล์ในเครื่องเราได้จริง ถ้าแค่อ่านให้ใส่ `:ro`

```bash
docker run -d --name cache -v cache-data:/data redis:8-alpine       # volume ชื่อ cache-data
docker run --rm -v "$PWD":/work:ro alpine ls /work                  # bind mount แบบอ่านอย่างเดียว
```

Volume ไม่ใช่ backup ถ้า disk พังก็หายเหมือนกัน ต้องสำรองแยก

## ให้ container คุยกัน

container ใน network ที่เราสร้างเอง เรียกกันด้วย **ชื่อ** ได้ Docker แปลงชื่อเป็น IP ให้

```bash
docker network create mynet
docker run -d --name db --network mynet redis:8-alpine
docker run --rm --network mynet redis:8-alpine redis-cli -h db ping    # PONG
```

ข้อผิดพลาดที่พบบ่อยที่สุด: ใช้ **`localhost`** เพื่อเรียก container อื่น ข้างใน container นั้น `localhost` คือ **ตัวมันเอง**

| เรียกจาก | ไปหา | ใช้ที่อยู่ |
|---|---|---|
| เครื่องเรา | container | `localhost:<port ที่ publish>` |
| container | container อื่นใน network เดียวกัน | `<ชื่อ>:<port ข้างใน>` |
| container | โปรแกรมบนเครื่องเรา (Docker Desktop) | `host.docker.internal:<port>` |

container คุยกันใน network เดียวกันได้ **โดยไม่ต้อง publish port** database จึงไม่ควรมี `-p`

network เริ่มต้นที่ได้เมื่อไม่ระบุ จะเรียกกันด้วยชื่อไม่ได้ จึงควรสร้างเองหรือใช้ Compose ซึ่งสร้างให้

## Docker Compose

แทนที่จะพิมพ์ `docker run` ยาว ๆ หลายครั้ง เขียนทั้งหมดในไฟล์เดียว นี่คือ [`labs/demo/compose.yaml`](../../labs/demo/compose.yaml)

```yaml
services:
  app:
    build:
      context: .
      args:
        APP_VERSION: ${TAG:-dev}
    image: ${IMAGE:-demo}:${TAG:-dev}
    environment:
      REDIS_URL: redis://redis:6379/0
    ports:
      - "127.0.0.1:${HOST_PORT:-8080}:8080"
    depends_on:
      redis:
        condition: service_healthy
    restart: unless-stopped

  redis:
    image: redis:8-alpine
    command: ["redis-server", "--appendonly", "yes"]
    volumes:
      - redis-data:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 5s
      timeout: 3s
      retries: 5
    restart: unless-stopped

volumes:
  redis-data:
```

| ส่วน | ความหมาย |
|---|---|
| `services` | รายชื่อ container ชื่อตรงนี้ใช้เรียกกันได้เลย เช่น `redis` ใน `REDIS_URL` |
| `build` | สร้าง image จาก Dockerfile ในโฟลเดอร์นี้ |
| `${TAG:-dev}` | ใช้ค่าตัวแปร `TAG` ถ้าไม่มีให้ใช้ `dev` |
| `depends_on` + `service_healthy` | รอให้ Redis **พร้อมใช้** ก่อนเปิดแอป |
| `healthcheck` | วิธีตรวจว่าพร้อม ถาม `ping` ทุก 5 วินาที |
| `restart: unless-stopped` | ล้มแล้วเปิดใหม่ เว้นแต่เราสั่งหยุดเอง |
| `--appendonly yes` | ให้ Redis บันทึกทุกการเขียนลง disk |
| `volumes` ท้ายไฟล์ | ประกาศ volume ที่ใช้ |

ถ้าเขียน `depends_on: [redis]` เฉย ๆ Compose รอแค่ให้ container **เปิด** ไม่ได้รอให้ **พร้อม** แอปอาจต่อ database ไม่ติดตอนเริ่ม ([Docker: startup order](https://docs.docker.com/compose/how-tos/startup-order/))

## คำสั่ง Compose

```bash
docker compose up --build --detach --wait   # build เปิด และรอจนทุกตัวพร้อม
docker compose ps                           # สถานะ
docker compose logs --follow app            # log เฉพาะ app
docker compose exec redis redis-cli keys '*'
docker compose config                       # ดูไฟล์หลังแทนค่าตัวแปรแล้ว
docker compose down                         # ลบ container และ network แต่เก็บ volume
```

> `docker compose down --volumes` **ลบข้อมูลด้วย** ใช้เฉพาะเมื่ออยากเริ่มใหม่หมด

ค่าที่ต่างกันในแต่ละเครื่องใส่ในไฟล์ `.env` ข้าง ๆ ได้ Compose อ่านให้เอง **อย่า commit ไฟล์นี้**

## Compose เหมาะกับอะไร

เหมาะกับการพัฒนาในเครื่อง การทดสอบใน CI และระบบเล็กบนเครื่องเดียว ถ้าต้องกระจายหลายเครื่องและย้ายงานเองเมื่อเครื่องล่ม จึงค่อยใช้ Kubernetes (บท 8)

## Lab

1. เปิด `labs/demo` ด้วย Compose แล้วรัน `./smoke-test.sh`
2. สร้างลิงก์ จำ id ไว้ แล้ว `docker compose down` และ `up` ใหม่ ลิงก์ต้องยังเปิดได้

   ```bash
   curl --json '{"url":"https://example.org/"}' http://localhost:8080/links
   curl -i http://localhost:8080/links/<id>
   ```

3. ทำข้อ 2 ซ้ำด้วย `down --volumes` แล้วเทียบผล
4. **ทำให้พัง:** เปลี่ยน `REDIS_URL` เป็น `redis://localhost:6379/0` แล้วสร้างลิงก์ อ่าน error จาก `docker compose logs app`
5. **ทำให้พัง:** `docker compose stop redis` แล้วเรียก `/healthz` กับ `/links` ทำไมผลต่างกัน และแบบนี้ดีหรือไม่

## เช็กความเข้าใจ

1. database ควรใช้ volume หรือ bind mount
2. ทำไม Redis ในไฟล์นี้ไม่มี `ports`
3. `depends_on` แบบสั้นรับประกันอะไร และไม่รับประกันอะไร

<details><summary>เฉลย</summary>

1. volume เพราะแอปเป็นเจ้าของข้อมูล เราไม่ต้องแก้ไฟล์เอง
2. แอปเรียกผ่าน network ภายในได้อยู่แล้ว ไม่เปิดออกจึงปลอดภัยกว่า
3. รับประกันลำดับการเปิด แต่ไม่รับประกันว่าพร้อมใช้

Lab ข้อ 5: `/healthz` ตั้งใจไม่ตรวจ Redis เพราะการ restart แอปไม่ช่วยให้ Redis กลับมา ถ้าตรวจ แอปจะถูกเปิดใหม่วนไปโดยเปล่าประโยชน์ การเฝ้าดู Redis ให้ทำแยกต่างหาก
</details>

[← 4.2](2-build.md) · [ถัดไป: 4.4 Registry, ความปลอดภัย และการแก้ปัญหา →](4-ship-debug.md)
