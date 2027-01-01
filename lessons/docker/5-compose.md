# 4.5 Docker Compose

**จบตอนนี้ทำได้:** เขียน `compose.yaml` เปิดทั้งระบบด้วยคำสั่งเดียว รู้ว่าตัวแปรมาจากไหน แก้เรื่องแอปเปิดก่อน database พร้อม และแยกค่าของ dev กับ production

**เวลา:** ประมาณ 2–3 ชั่วโมงรวมแบบฝึก · **ต้องรู้ก่อน:** [4.3](3-data.md) และ [4.4](4-network.md)

## 1. ทำไมต้องมี

ถึงตอนนี้เปิดแอปกับ Redis ต้องพิมพ์ประมาณนี้

```bash
docker network create shop
docker volume create redis-data
docker run -d --name redis --network shop -v redis-data:/data \
  redis:8-alpine redis-server --appendonly yes
# รอให้ redis พร้อม แล้ว...
docker run -d --name app --network shop -p 127.0.0.1:8080:8080 \
  -e REDIS_URL=redis://redis:6379/0 demo:1.0.0
```

ลืมตัวเลือกหนึ่งตัวก็พัง เพื่อนร่วมทีมต้องลอกทั้งหมด และตอนปิดต้องไล่ลบทีละอย่าง **Compose เขียนสภาพที่ต้องการลงไฟล์เดียว** แล้วให้เครื่องมือทำให้เป็นตามนั้น

ต่างจาก shell script ตรงที่ไฟล์นี้บอก **ผลลัพธ์** ไม่ใช่ขั้นตอน สั่งซ้ำกี่ครั้งก็ได้ Compose ทำเฉพาะส่วนที่ต่างจากไฟล์ แนวคิดนี้เรียกว่า **declarative** และจะเจออีกใน Terraform กับ Kubernetes

## 2. ไฟล์แรก

สร้างโฟลเดอร์ชื่อ `shop` แล้วเขียน `compose.yaml` (ต้องมี image `demo:1.0.0` ก่อน โดยสั่ง `docker build -t demo:1.0.0 .` ใน [`labs/demo`](../../labs/demo))

```yaml
services:
  app:
    image: demo:1.0.0
    environment:
      REDIS_URL: redis://redis:6379/0
    ports:
      - "127.0.0.1:${HOST_PORT:-8080}:8080"
    depends_on:
      redis:
        condition: service_healthy

  redis:
    image: redis:8-alpine
    command: ["redis-server", "--appendonly", "yes"]
    volumes:
      - redis-data:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 2s
      timeout: 3s
      retries: 5

volumes:
  redis-data:
```

เทียบกับ `docker run` ทีละส่วน

| ในไฟล์ | เทียบได้กับ |
|---|---|
| `services:` แต่ละชื่อ | หนึ่ง `docker run` และชื่อนี้ใช้เรียกกันผ่าน network ได้เลย |
| `image` | ชื่อ image |
| `environment` | `-e` |
| `ports` | `-p` ใส่เครื่องหมายคำพูดเสมอ กัน YAML อ่านเป็นตัวเลข |
| `volumes` ใน service | `-v` |
| `volumes` ล่างสุด | ประกาศว่ามี volume ชื่อนี้ ไม่ประกาศจะ error |
| `command` | คำสั่งที่พิมพ์ต่อท้าย image |
| ไม่ได้เขียน | `docker network create` Compose สร้างให้เอง |

## 3. เปิด

```console
$ docker compose up -d --wait
 Network shop_default Created
 Volume shop_redis-data Created
 Container shop-redis-1 Started
 Container shop-redis-1 Waiting
 Container shop-redis-1 Healthy
 Container shop-app-1 Starting
 Container shop-app-1 Started
 Container shop-app-1 Healthy
```

- `-d` ทำงานเบื้องหลัง
- `--wait` ไม่คืน prompt จนทุกตัวพร้อม ถ้าไม่พร้อมจะจบด้วย error เหมาะกับ script และ CI
- ทุกชื่อนำหน้าด้วย `shop` คือ **ชื่อ project** ซึ่งมาจากชื่อโฟลเดอร์ จึงเปิดหลายชุดบนเครื่องเดียวได้ เปลี่ยนด้วย `docker compose -p ชื่ออื่น`
- ลำดับชัดเจน Redis ขึ้น `Healthy` ก่อน แอปจึงเริ่ม

```console
$ docker compose ps
NAME           IMAGE            SERVICE   STATUS                   PORTS
shop-app-1     demo:1.0.0       app       Up 5 seconds (healthy)   127.0.0.1:8080->8080/tcp
shop-redis-1   redis:8-alpine   redis     Up 8 seconds (healthy)   6379/tcp
```

Redis แสดง `6379/tcp` ไม่มีลูกศร คือไม่ได้ publish ถูกต้องแล้ว แอปคุยกับมันภายใน network คนนอกเข้าไม่ได้

ลองใช้

```console
$ curl -s -X POST -H 'content-type: application/json' \
    -d '{"url":"https://example.com"}' http://127.0.0.1:8080/links
{"id":"xs--fXGo"}
$ curl -sI http://127.0.0.1:8080/links/xs--fXGo | head -1
HTTP/1.1 302 FOUND
$ docker compose exec redis redis-cli keys '*'
xs--fXGo
```

ครบวงจร request เข้าแอป แอปบันทึกลง Redis ผ่านชื่อ `redis`

## 4. แก้ไฟล์แล้วสั่งซ้ำ

สั่งซ้ำโดยไม่แก้อะไร

```console
$ docker compose up -d
 Container shop-redis-1 Running
 Container shop-app-1 Running
```

ไม่ทำอะไรเลย ทีนี้เปลี่ยน port ของแอป

```console
$ HOST_PORT=8085 docker compose up -d
 Container shop-redis-1 Running
 Container shop-app-1 Recreate
 Container shop-app-1 Recreated
 Container shop-app-1 Started
```

แอปถูก **สร้างใหม่** ส่วน Redis ไม่ถูกแตะ นี่คือคำสั่งเดียวที่ใช้ทั้งเปิดครั้งแรกและปรับแก้

สองคำสั่งที่เข้าใจผิดบ่อย

- **`docker compose restart` ไม่อ่านไฟล์ใหม่** แค่หยุดแล้วเปิดตัวเดิม แก้ `compose.yaml` แล้วต้อง `up -d`
- **`docker compose up` ไม่ build ใหม่ให้เอง** ถ้า image มีอยู่แล้ว แก้โค้ดแล้วต้อง `up -d --build`

## 5. ปิด

```console
$ docker compose down
 Container shop-app-1 Removed
 Container shop-redis-1 Removed
 Network shop_default Removed
$ docker volume ls --filter name=shop
DRIVER    VOLUME NAME
local     shop_redis-data
```

ลบ container และ network แต่ **เก็บ volume ไว้** เปิดใหม่ ลิงก์เดิมยังใช้ได้

```console
$ docker compose up -d --wait
$ curl -sI http://127.0.0.1:8080/links/xs--fXGo | head -1
HTTP/1.1 302 FOUND
```

| คำสั่ง | container | network | volume |
|---|---|---|---|
| `stop` | หยุด ยังอยู่ | อยู่ | อยู่ |
| `down` | ลบ | ลบ | **อยู่** |
| `down -v` | ลบ | ลบ | **ลบ ข้อมูลหายถาวร** |

`down -v` ดีตอนทดสอบ แต่ห้ามติดมือไปใช้บน server

คำสั่งประจำวันอื่น ๆ ใช้ **ชื่อ service** ไม่ใช่ชื่อ container

```bash
docker compose logs -f app
docker compose exec app sh
docker compose run --rm app python -V     # เปิด container ใหม่ชั่วคราวจาก service นี้
docker compose up -d --no-deps app        # ปรับเฉพาะ app ไม่แตะตัวอื่น
docker compose config                     # ดูไฟล์หลังแทนค่าครบแล้ว
```

## 6. แอปเปิดก่อน database พร้อม

`depends_on` แบบสั้น หลายคนเข้าใจว่ารอ ลองดู

```yaml
services:
  db:
    image: postgres:18-alpine
    environment: {POSTGRES_PASSWORD: pw}
  client:
    image: postgres:18-alpine
    environment: {PGPASSWORD: pw}
    command: ["psql", "-h", "db", "-U", "postgres", "-c", "select 1"]
    depends_on: [db]
```

```console
$ docker compose up client
 Container ready-db-1 Started
 Container ready-client-1 Started
psql: error: connection to server at "db" (172.19.0.2), port 5432 failed: Connection refused
	Is the server running on that host and accepting TCP/IP connections?
client-1 exited with code 2
```

Compose รอแค่ให้ `db` **เริ่ม** ไม่ใช่ **พร้อม** PostgreSQL ต้องเตรียมไฟล์อีกหลายวินาที ต้องบอกให้ครบสองส่วน คือสอนวิธีตรวจความพร้อม และสั่งให้รอผล

```yaml
services:
  db:
    image: postgres:18-alpine
    environment: {POSTGRES_PASSWORD: pw}
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -h 127.0.0.1 -U postgres"]
      interval: 2s
      timeout: 3s
      retries: 15
  client:
    # ...
    depends_on:
      db:
        condition: service_healthy
```

ใส่ `-h 127.0.0.1` เพราะช่วงเตรียมครั้งแรก PostgreSQL เปิดตัวชั่วคราวที่รับเฉพาะ socket ภายใน ถ้าตรวจผ่าน socket จะนึกว่าพร้อมเร็วเกินไป

| `condition` | รอจน |
|---|---|
| `service_started` | เริ่มแล้ว (ค่าเริ่มต้น) |
| `service_healthy` | healthcheck ผ่าน |
| `service_completed_successfully` | ทำงานจบด้วย 0 เหมาะกับงานเตรียมตารางก่อนเปิดแอป |

```yaml
services:
  migrate:
    image: my-app
    command: ["./manage.py", "migrate"]
  app:
    image: my-app
    depends_on:
      migrate: {condition: service_completed_successfully}
```

**แต่อย่าหยุดแค่นี้** `depends_on` ช่วยเฉพาะตอนเปิดผ่าน Compose ถ้า database ดับกลางวัน ไม่มีใครรอให้ ลองหยุด Redis ขณะแอปทำงาน

```console
$ docker compose stop redis
$ curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8085/links/xs--fXGo
500
```

แอปที่ดีต้องลองต่อใหม่เองเมื่อหลุด Compose แก้แทนไม่ได้

## 7. ตัวแปรมาจากไหน

เรื่องที่ทำให้เสียเวลามากที่สุดของ Compose เพราะมี **สองระบบที่หน้าตาเหมือนกัน**

1. **แทนค่าในไฟล์** `${TAG}` ใน `compose.yaml` ถูกแทนที่ก่อนเริ่มทำอะไร ค่ามาจาก shell หรือไฟล์ `.env`
2. **ตัวแปรใน container** แอปมองเห็น มาจาก `environment` กับ `env_file`

**ไฟล์ `.env` ป้อนให้ระบบที่ 1 เท่านั้น ไม่ได้เข้าไปใน container เอง** พิสูจน์ด้วยสามไฟล์

```bash
# .env
TAG=from-dotenv
GREETING=from-dotenv
```

```bash
# app.env
GREETING=from-env-file
ONLY=yes
```

```yaml
services:
  a:
    image: alpine
    command: ["sh", "-c", "echo GREETING=$$GREETING ONLY=$$ONLY TAG=[$$TAG]"]
    env_file: app.env
    environment:
      GREETING: from-environment
  b:
    image: alpine
    command: ["sh", "-c", "echo GREETING=$$GREETING"]
    environment:
      GREETING: ${GREETING}
```

```console
$ docker compose run --rm a
GREETING=from-environment ONLY=yes TAG=[]
$ docker compose run --rm b
GREETING=from-dotenv
$ GREETING=from-shell docker compose run --rm b
GREETING=from-shell
$ docker compose run --rm -e GREETING=from-cli a
GREETING=from-cli ONLY=yes TAG=[]
```

อ่านผลทีละบรรทัด

- `TAG=[]` ว่าง ทั้งที่อยู่ใน `.env` ยืนยันว่า `.env` ไม่ได้ส่งเข้า container
- `environment` ชนะ `env_file`
- `b` ได้ค่าจาก `.env` เพราะเราเขียน `${GREETING}` เชื่อมให้เอง
- ค่าจาก shell ชนะ `.env`
- `-e` ชนะทุกอย่าง

`$$` สองตัวคือบอก Compose ว่า "อย่าแทนค่า ส่ง `$` ตัวจริงไปให้ shell ใน container" ลืมข้อนี้ใน `healthcheck` บ่อยมาก

**เขียนกันพลาด**

| เขียน | ผล |
|---|---|
| `${TAG}` | ถ้าไม่มีได้ค่าว่าง พร้อมคำเตือน |
| `${TAG:-dev}` | ถ้าไม่มีใช้ `dev` |
| `${TAG:?ต้องระบุ TAG}` | ถ้าไม่มี **หยุดทันที** |

```console
$ docker compose up -d
error while interpolating services.app.image: required variable TAG is missing a value: ต้องระบุ TAG
```

ระบบจริงควรใช้แบบสุดท้าย พังทันทีพร้อมเหตุผล ดีกว่าขึ้นผิดเวอร์ชันเงียบ ๆ ([ลำดับความสำคัญทั้งหมด](https://docs.docker.com/compose/how-tos/environment-variables/envvars-precedence/))

สงสัยเมื่อไรใช้ `docker compose config` มันพิมพ์ไฟล์หลังแทนค่าแล้ว และช่วยจับคำสะกดผิดด้วย

```text
validating compose.yaml: services.a.envronment false schema
```

## 8. ไฟล์เดียวหลายสภาพแวดล้อม

อย่าคัดลอกเป็นสองไฟล์เต็ม เพราะจะค่อย ๆ ต่างกันจนไม่มีใครรู้ว่าต่างตรงไหน เขียนไฟล์หลัก แล้วอีกไฟล์เขียน **เฉพาะส่วนที่ต่าง**

```yaml
# compose.yaml
services:
  web:
    image: nginx:alpine
    ports: ["127.0.0.1:8080:80"]
    environment: {A: "1", B: "1"}
```

```yaml
# compose.prod.yaml
services:
  web:
    ports: ["127.0.0.1:9090:80"]
    environment: {B: "2"}
```

```console
$ docker compose -f compose.yaml -f compose.prod.yaml config
services:
  web:
    environment:
      A: "1"
      B: "2"
    ports:
      - host_ip: 127.0.0.1
        target: 80
        published: "8080"
      - host_ip: 127.0.0.1
        target: 80
        published: "9090"
```

`B` ถูกแทนที่ตามคาด แต่ **`ports` ต่อกันเป็นสองอัน** port เดิมยังเปิดอยู่ กฎคือ

- **ค่าเดี่ยวและ map** ไฟล์หลังชนะทีละ key
- **รายการ** เช่น `ports` ต่อท้าย
- `command`, `entrypoint` และ `healthcheck.test` แทนที่ทั้งก้อน

ต้องการแทนที่รายการใช้ `!override` ต้องการลบใช้ `!reset` ([merge rules](https://docs.docker.com/reference/compose-file/merge/))

```yaml
    ports: !override ["127.0.0.1:9090:80"]
    build: !reset null
```

ตรวจด้วย `config` ทุกครั้งก่อน `up` ไฟล์ชื่อ `compose.override.yaml` ถูกรวมให้เองโดยไม่ต้องใส่ `-f` เหมาะกับค่าของเครื่องพัฒนา **แต่แปลว่าถ้าไฟล์นี้หลุดขึ้น server ก็ถูกใช้ด้วย**

## 9. ใช้ตอนพัฒนา

### แก้โค้ดแล้วเห็นผลเลย

```yaml
services:
  app:
    build: .
    develop:
      watch:
        - action: sync+restart
          path: ./app.py
          target: /app/app.py
        - action: rebuild
          path: requirements.txt
```

```console
$ docker compose watch
Watch enabled
Syncing service "app" after 1 changes were detected
 Container w-app-1 Restarting
service(s) ["app"] restarted
```

แก้ `app.py` จะคัดลอกไฟล์เข้าไปแล้วเปิดใหม่ แก้ `requirements.txt` จะ build ใหม่ ดีกว่า bind mount ตรงที่เลือกได้ว่าไฟล์ไหนทำอะไร และไม่ทับ `node_modules` ผู้ใช้ใน container ต้องมีสิทธิ์เขียนไฟล์ปลายทาง ([watch](https://docs.docker.com/compose/how-tos/file-watch/))

### เปิดบางตัวเมื่อต้องการ

```yaml
services:
  tools:
    image: alpine
    command: ["echo", "เครื่องมือ"]
    profiles: [debug]
```

`docker compose up` จะข้าม ต้องสั่ง `docker compose --profile debug up` หรือ `run` ตรง ๆ

### เปิดหลายตัว

```console
$ docker compose up -d --scale web=3
 Container misc-web-1 Started
 Container misc-web-2 Started
 Container misc-web-3 Started
```

ใช้ได้เฉพาะ service ที่ **ไม่ได้ตรึง port ของเครื่องแม่** และไม่ได้ตั้ง `container_name` มิฉะนั้นตัวที่สองจะชนทันที

## 10. ความลับ

`environment` เห็นได้จาก `docker inspect` และมักหลุดไปใน log Compose มี `secrets` ที่ส่งเป็นไฟล์แทน

```yaml
services:
  db:
    image: postgres:18-alpine
    environment:
      POSTGRES_PASSWORD_FILE: /run/secrets/pw
    secrets: [pw]

secrets:
  pw:
    file: ./secrets/pw
```

```console
$ docker inspect pgs-db-1 -f '{{range .Config.Env}}{{println .}}{{end}}' | grep -i pass
POSTGRES_PASSWORD_FILE=/run/secrets/pw
```

เห็นแค่ path ไม่เห็นรหัส ตัวแปรลงท้าย `_FILE` เป็นธรรมเนียมของ image ทางการหลายตัว ไม่ใช่ความสามารถของ Docker แอปของเราต้องเขียนให้อ่านไฟล์เอง

**ข้อจำกัดที่ต้องรู้** ไฟล์ต้นทางบนเครื่องยังเป็นข้อความธรรมดา Compose แค่ mount เข้าไป ไม่ได้เข้ารหัส ต้องใส่ `.gitignore` และจำกัดสิทธิ์อ่าน ระบบใหญ่ใช้ตู้เก็บความลับแยก

## 11. เมื่อไรไม่พอ

Compose ดูแล **เครื่องเดียว** เครื่องดับทุกอย่างดับ เหมาะกับเครื่องพัฒนา, การทดสอบใน CI และระบบเล็กที่หยุดสั้น ๆ ได้ เมื่อต้องการหลายเครื่อง เปิดใหม่เองข้ามเครื่อง หรือ deploy โดยไม่มีช่วงหยุด ให้ไปต่อที่ ECS หรือ [Kubernetes](../08-kubernetes.md) แนวคิดที่เรียนมาใช้ต่อได้หมด

## แบบฝึก

1. เขียน `compose.yaml` ให้แอปของตัวเองกับ PostgreSQL จากไฟล์เปล่า ให้ `docker compose up -d --wait` ผ่านในเครื่องที่ไม่เคยมี image ใดมาก่อน
2. ทำตามการทดลองตัวแปรในหัวข้อ 7 แต่ **ทายผลก่อน** ทุกบรรทัด
3. เขียน `compose.prod.yaml` ให้ `demo` ใช้ port 80 โดยไม่เหลือ 8080 ตรวจด้วย `config`
4. แยก network เป็น `front` กับ `back` ตาม[ตอน 4.4](4-network.md)
5. **ทำให้พัง:** ลบ `condition: service_healthy` แล้วเปลี่ยน Redis เป็น PostgreSQL ดูว่าแอปทำอย่างไร
6. **โจทย์ซ่อม:** [drill ข้อ 5](../../labs/docker/drills)

## เช็กความเข้าใจ

1. แก้ `compose.yaml` แล้ว `docker compose restart` ทำไมไม่เปลี่ยน
2. ตัวแปรใน `.env` แอปมองไม่เห็น เพราะอะไร แก้อย่างไร
3. `depends_on: [db]` ไม่พอเพราะอะไร
4. override `ports` แล้ว port เดิมยังอยู่ แก้อย่างไร
5. `down` กับ `down -v` ต่างกันอย่างไร

<details><summary>เฉลย</summary>

1. `restart` เปิด container ตัวเดิม ต้อง `up -d` ให้สร้างใหม่ตามไฟล์
2. `.env` ใช้แทนค่าในไฟล์เท่านั้น ต้องเขียน `environment: {X: ${X}}` หรือใช้ `env_file`
3. รอแค่เริ่ม ไม่รอพร้อม ต้องมี `healthcheck` กับ `condition: service_healthy` และแอปควรลองต่อใหม่เองได้
4. รายการถูกต่อท้าย ใช้ `!override`
5. `-v` ลบ volume ด้วย ข้อมูลหายถาวร
</details>

## อ่านต่อ

[Compose file reference](https://docs.docker.com/reference/compose-file/) · [Startup order](https://docs.docker.com/compose/how-tos/startup-order/) · [Networking](https://docs.docker.com/compose/how-tos/networking/) · [Use in production](https://docs.docker.com/compose/how-tos/production/)

[← 4.4](4-network.md) · [ถัดไป: 4.6 Dockerfile ขั้นสูง →](6-advanced-build.md)
