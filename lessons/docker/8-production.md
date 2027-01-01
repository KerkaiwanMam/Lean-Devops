# 4.8 Docker บนระบบจริง

**จบตอนนี้ทำได้:** ดูแล server ที่รัน Docker เครื่องเดียวได้โดย disk ไม่เต็ม ระบบกลับมาเองหลัง reboot และแยก config ของแต่ละที่อย่างเป็นระเบียบ

## ปัญหาอันดับหนึ่ง: log กิน disk จนเต็ม

Docker เก็บ log ด้วย `json-file` เป็นค่าเริ่มต้น และ **ไม่จำกัดขนาด** ([Docker](https://docs.docker.com/engine/logging/drivers/json-file/)) ตั้งให้ทั้งเครื่องใน `/etc/docker/daemon.json`

```json
{
  "log-driver": "local",
  "log-opts": { "max-size": "20m", "max-file": "5" },
  "live-restore": true
}
```

```bash
sudo dockerd --validate --config-file /etc/docker/daemon.json
sudo systemctl restart docker
```

- `local` หมุนไฟล์ให้เองและบีบอัด ส่วน `docker logs` ใช้ได้ตามปกติ
- `live-restore` ให้ container ทำงานต่อขณะ dockerd ปิดหรือ restart
- **มีผลกับ container ที่สร้างใหม่เท่านั้น** ตัวเดิมต้องสร้างใหม่

ตั้งเฉพาะบาง service ใน Compose ก็ได้

```yaml
logging:
  driver: local
  options:
    max-size: 10m
    max-file: "3"
```

## Restart policy

| ค่า | เปิดใหม่เมื่อ |
|---|---|
| `no` | ไม่เลย (ค่าเริ่มต้น) |
| `on-failure:3` | จบด้วย exit code ไม่ใช่ 0 ลองไม่เกิน 3 ครั้ง |
| `always` | ทุกกรณี รวมถึงหลัง reboot แม้เราเคยสั่งหยุดไว้ |
| `unless-stopped` | เหมือน `always` แต่จำว่าเราสั่งหยุด **ใช้ตัวนี้เป็นหลัก** |

> **เข้าใจผิดบ่อย:** container ที่ `unhealthy` **ไม่ถูกเปิดใหม่เอง** ทดสอบกับ `--restart always` แล้วยังค้างเป็น `unhealthy` โดยไม่ restart เพราะ restart policy ดูแค่ว่า process จบหรือยัง healthcheck มีไว้ให้ Compose รอ และให้ระบบ monitor เห็น ส่วน Kubernetes มี liveness probe ที่เปิดใหม่ให้จริง

## ตั้ง healthcheck ให้ดี

| ค่า | ความหมาย |
|---|---|
| `interval` | ตรวจทุกกี่วินาที |
| `timeout` | รอคำตอบนานสุด |
| `retries` | พลาดติดกันกี่ครั้งจึงนับว่าเสีย |
| `start_period` | ช่วงเริ่มต้นที่พลาดได้โดยไม่นับ |

ตรวจเฉพาะ **ตัวแอปเอง** และให้เบา image ที่ไม่มี `curl` ใช้ภาษาของแอปแทน อย่างที่ `demo` ใช้ Python

## จำกัดทรัพยากร

ใน Compose:

```yaml
deploy:
  resources:
    limits:
      cpus: "0.50"
      memory: 256M
```

หาค่าที่เหมาะโดยดู `docker stats` ตอนใช้งานจริง แล้วเผื่อจากค่าสูงสุด ตั้งต่ำไปจะโดน OOM ไม่ตั้งเลยแอปตัวเดียวอาจทำทั้งเครื่องล่ม

## แยก dev กับ production

ใช้ไฟล์หลักหนึ่งไฟล์ แล้วซ้อนด้วยไฟล์ที่เขียนเฉพาะส่วนต่าง ตัวอย่าง `compose.prod.yaml` ของ `demo`:

```yaml
services:
  app:
    image: ghcr.io/<ชื่อ>/demo:${TAG:?ต้องระบุ TAG}
    build: !reset null
    ports: !override
      - "80:8080"
    deploy:
      resources:
        limits:
          cpus: "0.50"
          memory: 256M
    logging:
      driver: local
```

```bash
TAG=1.4.2 docker compose -f compose.yaml -f compose.prod.yaml config   # ดูผลหลังรวมก่อนเสมอ
TAG=1.4.2 docker compose -f compose.yaml -f compose.prod.yaml up -d --wait
```

- ค่าเดี่ยว เช่น `image` ไฟล์หลังชนะ
- รายการ เช่น `ports` จะ **ต่อกัน** ไม่ได้แทนที่ จึงต้องใช้ `!override`
- `!reset` ลบค่าจากไฟล์แรกทิ้ง ([Docker: merge](https://docs.docker.com/reference/compose-file/merge/))
- `${TAG:?ข้อความ}` หยุดทันทีถ้าลืมตั้ง ดีกว่าขึ้นผิดเวอร์ชันเงียบ ๆ
- ถ้าตั้งชื่อไฟล์ว่า `compose.override.yaml` Compose จะรวมให้เองโดยไม่ต้องระบุ เหมาะกับค่าของเครื่องพัฒนา

### เปิดบาง service เมื่อต้องการ

```yaml
services:
  debug:
    image: redis:8-alpine
    command: ["redis-cli", "-h", "redis", "monitor"]
    profiles: [debug]
```

`docker compose up` จะข้ามไป เปิดด้วย `docker compose --profile debug up`

### พัฒนาโดยไม่ต้อง build เอง

```yaml
develop:
  watch:
    - action: sync+restart
      path: ./app.py
      target: /app/app.py
    - action: rebuild
      path: requirements.txt
```

`docker compose watch` คัดลอกไฟล์ที่แก้เข้า container แล้วเปิดแอปใหม่ และ build ใหม่เฉพาะเมื่อ dependency เปลี่ยน

## ความลับ

| วิธี | ใครเห็นได้ | ใช้เมื่อ |
|---|---|---|
| `environment` ในไฟล์ | ทุกคนที่เห็น repo | ไม่ใช้กับความลับ |
| `.env` ที่ไม่ commit | คนบนเครื่อง และ `docker inspect` | งานส่วนตัว |
| **`secrets`** | เฉพาะ container ที่ระบุ เป็นไฟล์ใน `/run/secrets/` | ค่าเริ่มต้นที่ดี |
| ตู้เก็บความลับภายนอก | ตามสิทธิ์ และมีบันทึกการเข้าถึง | บริษัท (รอบ 7) |

```yaml
services:
  db:
    image: postgres:18-alpine
    environment:
      POSTGRES_PASSWORD_FILE: /run/secrets/db_password
    secrets: [db_password]

secrets:
  db_password:
    file: ./secrets/db_password
```

image ทางการหลายตัวรองรับตัวแปรที่ลงท้าย `_FILE` เพื่ออ่านค่าจากไฟล์ ใช้กับ Compose ไฟล์ต้นทางยังเป็นข้อความธรรมดาบนเครื่อง จึงต้องจำกัดสิทธิ์อ่าน และใส่ใน `.gitignore`

## งานดูแลประจำ

| ความถี่ | ทำอะไร |
|---|---|
| ทุกวัน (ให้ระบบเตือน) | disk, container ที่ `unhealthy` หรือ restart วน |
| ทุกสัปดาห์ | `docker image prune --all --filter "until=168h"` ลบ image ที่ไม่ได้ใช้และเก่ากว่า 7 วัน |
| ทุกเดือน | อัปเดต base image และ Docker, ลองกู้ backup |

ก่อนลบ image เก่า ตรวจว่ายังเหลือเวอร์ชันก่อนหน้าไว้ rollback หรือ pull กลับจาก registry ได้

```bash
docker events --since 1h                                   # เกิดอะไรขึ้นบ้าง
docker ps --filter health=unhealthy
docker inspect app --format '{{.RestartCount}} {{.State.Status}}'
```

## เครื่องเดียวพอเมื่อไร

Compose เครื่องเดียวเหมาะกับระบบภายในหรือระบบที่หยุดสั้น ๆ ได้ ถึงเวลาเปลี่ยนเมื่อ **เครื่องเดียวล่มแล้วรับไม่ได้** ต้องขยายหลายเครื่องอัตโนมัติ หรือต้อง deploy โดยไม่มีช่วงหยุดเลย ตัวเลือกถัดไปคือ ECS หรือ Kubernetes (รอบ 5–6)

## Checklist ก่อนขึ้นจริง

- [ ] image ระบุ tag ชัดเจน ไม่ใช่ `latest`
- [ ] ไม่รันเป็น root, `cap_drop: [ALL]`, `read_only: true` เท่าที่แอปรับได้
- [ ] จำกัด memory และ CPU
- [ ] จำกัดขนาด log
- [ ] `restart: unless-stopped` และลอง reboot เครื่องจริงแล้ว
- [ ] มี healthcheck และมีคนได้รับแจ้งเมื่อ `unhealthy`
- [ ] database ไม่ publish port ออกข้างนอก
- [ ] ความลับไม่อยู่ใน image หรือ repo
- [ ] สำรองข้อมูลและเคยลองกู้แล้ว
- [ ] รู้คำสั่ง rollback และเคยลองแล้ว

## Lab

1. เขียน `compose.prod.yaml` ให้ `demo` ตรวจด้วย `config` ว่า port เก่าหายไป
2. เปิด container ที่พ่น log ไม่หยุดโดยตั้ง `--log-opt max-size=10k --log-opt max-file=2` แล้วดูว่า `docker logs` เห็นย้อนหลังได้แค่ไหน
3. ทำให้ `demo` เป็น `unhealthy` โดยแก้ healthcheck ให้ผิด ดูว่า Docker ทำอะไรหรือไม่
4. เติม checklist ข้างบนให้ครบกับ `demo` จดข้อที่ยังไม่ผ่าน
5. **ทำให้พัง:** ตั้ง memory ของ `demo` เป็น `20M` แล้วอธิบายสิ่งที่เห็นใน `docker ps` และ `docker events`

## เช็กความเข้าใจ

1. server รัน Docker มาหนึ่งปีแล้ว disk เต็ม จะดูอะไรก่อน
2. container `unhealthy` มา 2 ชั่วโมงแต่ไม่ restart เพราะอะไร
3. ใส่ `ports` ในไฟล์ override แล้ว port เดิมยังเปิดอยู่ เพราะอะไร

<details><summary>เฉลย</summary>

1. log ที่ไม่จำกัดขนาดกับ image เก่า ดูด้วย `docker system df` และขนาดใน `/var/lib/docker/containers`
2. restart policy ดูแค่ process จบ ไม่ดูผล healthcheck
3. Compose ต่อรายการเข้าด้วยกัน ต้องใช้ `!override`
</details>

[← 4.7](7-network-storage.md) · [สอบจบบท 4](../04-containers.md#สอบจบบท) · [ถัดไป: บท 5 CI/CD →](../05-cicd.md)
