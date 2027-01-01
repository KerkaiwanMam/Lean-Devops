# 4.10 Docker บนระบบจริง

**จบตอนนี้ทำได้:** ดูแล server เครื่องเดียวที่รัน Docker ให้ disk ไม่เต็ม กลับมาเองหลัง reboot deploy เวอร์ชันใหม่ได้ และย้อนกลับได้เมื่อพัง

**เวลา:** ประมาณ 2–3 ชั่วโมงรวมแบบฝึก · **ต้องรู้ก่อน:** [4.5](5-compose.md) และ [4.7](7-registry-security.md)

ทุกอย่างก่อนหน้านี้ทำให้แอป *เปิดได้* ตอนนี้ว่าด้วยการให้มัน *อยู่ได้* เป็นเดือนโดยไม่มีใครเฝ้า

## 1. Log กิน disk จนเต็ม

ปัญหานี้มาแน่นอน แค่ช้าหรือเร็ว Docker เก็บ log ด้วยรูปแบบ `json-file` เป็นค่าเริ่มต้น และ **ไม่จำกัดขนาด** ทดลองพิมพ์ 60,000 บรรทัดสามแบบ

| ตั้งค่า | พื้นที่ที่ใช้ | `docker logs` ย้อนได้ถึง |
|---|---|---|
| ค่าเริ่มต้น | 7.6 MB และโตไม่หยุด | บรรทัดแรก |
| `json-file` + `max-size=1m` + `max-file=3` | ไม่เกิน 3 MB | บรรทัดที่ 38,000 |
| `local` | 5.1 MB หมุนไฟล์ให้เอง | บรรทัดแรก (ยังไม่ถึงเพดาน) |

60,000 บรรทัดฟังดูเยอะ แต่เว็บที่มี 10 request ต่อวินาทีใช้เวลาไม่ถึงสองชั่วโมง

ทำไม json กินที่กว่าข้อความจริง เพราะห่อทุกบรรทัด

```json
{"log":"line 0 xxxx...\n","stream":"stdout","time":"2027-01-01T11:40:53.158429472Z"}
```

Docker แนะนำให้ใช้ `local` ซึ่งหมุนไฟล์ให้ และใช้รูปแบบที่ประหยัดกว่า ที่ไม่ตั้งเป็นค่าเริ่มต้นเพราะต้องเข้ากันได้กับของเก่า ([configure logging](https://docs.docker.com/engine/logging/configure/)) ตั้งทั้งเครื่องใน `/etc/docker/daemon.json`

```json
{
  "log-driver": "local",
  "log-opts": { "max-size": "20m", "max-file": "5" },
  "live-restore": true
}
```

- ค่าใน `log-opts` ต้องเป็นข้อความในฟันหนู แม้เป็นตัวเลข `"5"` ไม่ใช่ `5`
- ตรวจก่อน restart เสมอ ไฟล์ผิดแม้แต่จุลภาคเดียว dockerd จะไม่ขึ้น และทุกแอปลงไปด้วย

```bash
sudo dockerd --validate --config-file /etc/docker/daemon.json
sudo systemctl restart docker
```

- **มีผลเฉพาะ container ที่สร้างใหม่** ตัวเดิมใช้ค่าเดิมจนกว่าจะสร้างใหม่ ตรวจด้วย `docker inspect app -f '{{.HostConfig.LogConfig}}'`

ตั้งเฉพาะบาง service ใน Compose ได้

```yaml
    logging:
      driver: local
      options:
        max-size: 10m
        max-file: "3"
```

log ในเครื่องหายเมื่อลบ container ระบบที่ต้องค้นย้อนหลังต้องส่งออกไปเก็บที่อื่น ([บท 10](../10-observability-sre.md))

## 2. ให้กลับมาเอง

| ค่า | เปิดใหม่เมื่อ |
|---|---|
| `no` | ไม่เลย (ค่าเริ่มต้น) |
| `on-failure:3` | จบด้วยรหัสไม่ใช่ 0 ไม่เกิน 3 ครั้ง ไม่เปิดให้หลัง daemon restart |
| `always` | ทุกกรณี หลัง reboot เปิดให้แม้เราเคยสั่งหยุดไว้ |
| `unless-stopped` | เหมือน `always` แต่ถ้าเราสั่งหยุดไว้ จะไม่เปิดเอง **ใช้ตัวนี้เป็นหลัก** |

([restart policies](https://docs.docker.com/engine/containers/start-containers-automatically/))

พังวนแล้ว Docker จะเว้นช่วงนานขึ้นเรื่อย ๆ เพื่อไม่ให้เครื่องทำงานหนัก เวลาจริงจาก container ที่พังทุกครั้ง

```text
11:40:52.443 start
11:40:52.674 start     +0.2 วินาที
11:40:52.997 start     +0.3
11:40:53.531 start     +0.5
11:40:54.445 start     +0.9
11:40:56.160 start     +1.7
11:40:59.481 start     +3.3
11:41:05.997 start     +6.5
```

ส่วน `on-failure:3` ยอมแพ้ที่ 3 ครั้งแล้วค้างเป็น `Exited (1)`

### Healthcheck ไม่ได้เปิดใหม่ให้

```console
$ docker run -d --name hc --health-cmd 'test -f /ok' --health-interval 2s --health-retries 2 \
    --restart always alpine sleep 600
$ docker inspect hc -f '{{.State.Health.Status}} restarts={{.RestartCount}}'
unhealthy restarts=0
```

ป่วยแล้ว ตั้ง `always` ไว้ด้วย แต่ **ไม่เคย restart เลย** เพราะ restart policy ดูแค่ว่า process จบหรือยัง โปรแกรมที่ค้างแต่ไม่ตายจะค้างอยู่อย่างนั้น แล้ว healthcheck มีไว้ทำไม

- ให้ `depends_on` และ `up --wait` ใน Compose รอได้ถูกจังหวะ
- ให้ระบบเตือนเห็น ด้วย `docker ps --filter health=unhealthy`
- Kubernetes มี liveness probe ที่เปิดใหม่ให้จริง

ตั้งค่าให้สมเหตุผล

| ค่า | ความหมาย | แนวทาง |
|---|---|---|
| `interval` | ตรวจทุกกี่วินาที | 10–30 วินาที |
| `timeout` | รอคำตอบนานสุด | น้อยกว่า `interval` |
| `retries` | พลาดติดกันกี่ครั้งจึงนับว่าป่วย | 3 |
| `start_period` | ช่วงแรกที่พลาดได้ไม่นับ | นานกว่าเวลาเปิดแอปจริง |

ตรวจเฉพาะ **ตัวแอปเอง** ถ้าตรวจไปถึง database ด้วย วันที่ database สะดุด ทุกแอปจะป่วยพร้อมกันทั้งที่เปิดใหม่ก็ไม่ช่วย

### Reboot จริงสักครั้ง

`--restart` ใช้ได้เมื่อ Docker เองเปิดหลัง boot

```bash
sudo systemctl is-enabled docker     # ต้องได้ enabled
```

แล้ว reboot server ตอนที่พร้อมดูแล ดีกว่ารู้ว่าใช้ไม่ได้ตอนไฟดับตีสาม

### live-restore

ปกติ restart `dockerd` แล้วทุก container ถูกปิด ตั้ง `"live-restore": true` ให้ทำงานต่อได้ ใช้ได้กับการอัปเดตรุ่นย่อย เช่น 29.10.1 ไป 29.10.2 แต่ **ไม่รองรับการข้ามรุ่นใหญ่** ([live restore](https://docs.docker.com/engine/daemon/live-restore/))

## 3. จำกัดทรัพยากร

```yaml
    deploy:
      resources:
        limits:
          cpus: "0.50"
          memory: 256M
```

หาค่าอย่างไร เปิดใช้จริงสักพัก ดู `docker stats` ช่วงที่คนใช้มากที่สุด เผื่อขึ้นไปราวครึ่งหนึ่ง แล้วปรับจากของจริง ตั้งต่ำไปได้แบบนี้

```console
$ docker run --rm --memory 20m demo:1.0.0; echo rc=$?
[2027-01-01 11:53:36 +0000] [1] [INFO] Starting gunicorn 27.0.1
[2027-01-01 11:53:36 +0000] [1] [INFO] Listening at: http://0.0.0.0:8080 (1)
rc=137
```

เปิดได้แวบเดียวแล้วหาย ไม่มี error รวมเพดานของทุกตัวไม่ควรเกิน memory ของเครื่อง และเหลือให้ระบบปฏิบัติการด้วย

## 4. ไฟล์ production

ใช้ไฟล์หลักกับไฟล์ส่วนต่างตาม[ตอน 4.5](5-compose.md#8-ไฟล์เดียวหลายสภาพแวดล้อม) ตัวอย่างของ `demo`

```yaml
# compose.prod.yaml
services:
  app:
    image: ghcr.io/<ชื่อ>/demo:${TAG:?ต้องระบุ TAG}
    build: !reset null
    ports: !override
      - "127.0.0.1:8080:8080"
    read_only: true
    tmpfs: [/tmp]
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]
    restart: unless-stopped
    deploy:
      resources:
        limits:
          cpus: "0.50"
          memory: 256M
    logging:
      driver: local
```

- **`build: !reset null`** server ไม่ build เอง ใช้ image ที่ผ่านการทดสอบใน CI แล้วเท่านั้น
- **`TAG:?`** ลืมใส่แล้วหยุด ไม่เดาให้
- **`127.0.0.1`** ให้ reverse proxy เช่น nginx หรือ Caddy รับจากภายนอกและจัดการ HTTPS แล้วส่งต่อ

## 5. Deploy และย้อนกลับ

ไฟล์ย่อเพื่อทดลอง

```yaml
services:
  app:
    image: demo:${TAG:?ต้องระบุ TAG}
    ports: ["127.0.0.1:8078:8080"]
    restart: unless-stopped
```

ขึ้นรุ่น 1.0.0 แล้วตรวจ

```console
$ TAG=1.0.0 docker compose up -d --wait
 Container roll-app-1 Healthy
$ curl -s http://127.0.0.1:8078/version
{"version":"1.0.0"}
```

ขึ้นรุ่น 1.1.0 ที่ตั้งใจทำให้พัง

```console
$ TAG=1.1.0 docker compose up -d --wait --wait-timeout 20; echo rc=$?
 Container roll-app-1 Recreated
 Container roll-app-1 Started
container roll-app-1 is unhealthy
rc=1
$ TAG=1.1.0 docker compose logs --tail 1 app
app-1  | อ่าน config ไม่ได้
```

`--wait` ทำให้คำสั่งจบด้วย error CI จึงรู้ว่าพังและหยุดได้ ถ้าไม่ใส่ จะได้ rc=0 และทุกคนนึกว่าสำเร็จ ย้อนกลับคือสั่งเลขเดิม

```console
$ TAG=1.0.0 docker compose up -d --wait
$ curl -s http://127.0.0.1:8078/version
{"version":"1.0.0"}
```

rollback ง่ายเพราะสามอย่างที่เตรียมไว้ คือ tag ไม่ซ้ำ, image เก่ายังอยู่ และมีคนจดว่ารุ่นก่อนหน้าคืออะไร ขาดข้อใดข้อหนึ่งก็ย้อนไม่ได้

**ข้อจำกัดสองข้อที่ต้องรู้**

1. **มีช่วงหยุด** Compose ปิดตัวเก่าก่อนเปิดตัวใหม่ และเมื่อรุ่นใหม่พัง ตัวเก่า **หายไปแล้ว** ไม่ย้อนให้เอง อยากไม่มีช่วงหยุดต้องมีสองชุดสลับกันหลัง load balancer (ลองได้ใน [lab HA](../../labs/ha)) หรือใช้ระบบที่ทำให้ เช่น ECS หรือ Kubernetes
2. **image ย้อนได้ database ย้อนไม่ได้** ถ้ารุ่นใหม่เปลี่ยนโครงสร้างตารางไปแล้ว รุ่นเก่าอาจอ่านไม่ออก ให้เปลี่ยนเป็นขั้น คือเพิ่มของใหม่โดยไม่ลบของเก่า รอให้ทุกอย่างนิ่ง แล้วค่อยลบในรุ่นถัดไป

script deploy ที่ใช้ได้จริงอยู่ที่ [`labs/demo/deploy.sh`](../../labs/demo/deploy.sh)

## 6. งานประจำ

| ความถี่ | ทำอะไร |
|---|---|
| ตลอดเวลา (ให้ระบบเตือน) | disk เกิน 80%, container ที่ป่วยหรือ restart วน |
| ทุกวัน | สำรองข้อมูลออกนอกเครื่อง |
| ทุกสัปดาห์ | ลบ image เก่า |
| ทุกเดือน | build ใหม่รับ security patch, อัปเดต Docker, **ลองกู้ backup** |

```bash
docker image prune --all --filter "until=168h"
```

ลบ image ที่ไม่มีใครใช้และสร้างมาเกิน 7 วัน เลข `until` นับจากวันที่ **สร้าง** image ไม่ใช่วันที่ดึงมา ก่อนตั้งให้ทำเอง ตรวจว่ารุ่นก่อนหน้ายังดึงจาก registry ได้ ไม่อย่างนั้นเพิ่งลบทางย้อนกลับของตัวเองไป

ตรวจสุขภาพเร็ว ๆ

```bash
docker ps --filter health=unhealthy
docker ps -q | xargs docker inspect -f '{{.Name}} restarts={{.RestartCount}}'
docker events --since 1h --until 0s --filter event=oom --filter event=die
df -h /var/lib/docker
```

## 7. เครื่องเดียวพอเมื่อไร

Compose บนเครื่องเดียวเหมาะกับระบบภายใน เว็บเล็ก และงานที่หยุดห้านาทีได้ อย่ารีบไป Kubernetes เพราะใคร ๆ ก็ใช้ มันเพิ่มสิ่งที่ต้องดูแลมาก เปลี่ยนเมื่อมีเหตุผลข้อใดข้อหนึ่ง

- เครื่องเดียวล่มแล้วธุรกิจรับไม่ได้
- ต้องเพิ่มลดเครื่องตามจำนวนคนใช้
- ต้อง deploy โดยไม่มีช่วงหยุด และทำบ่อย

## Checklist ก่อนขึ้นจริง

- [ ] image ระบุ tag ที่ย้อนถึง commit ได้ ไม่ใช่ `latest`
- [ ] ไม่รันเป็น root, `cap_drop: [ALL]`, `read_only: true` เท่าที่แอปรับได้
- [ ] แอปรับ SIGTERM วัดเวลา `docker stop` แล้ว
- [ ] จำกัด memory และ CPU
- [ ] จำกัดขนาด log
- [ ] `restart: unless-stopped` และลอง reboot เครื่องจริงแล้ว
- [ ] มี healthcheck และมีคนได้รับแจ้งเมื่อป่วย
- [ ] database ไม่ publish port ออกข้างนอก
- [ ] ความลับไม่อยู่ใน image หรือ repo
- [ ] สำรองข้อมูลออกนอกเครื่อง และเคยลองกู้แล้ว
- [ ] รู้คำสั่ง rollback และเคยลองแล้ว

## แบบฝึก

1. เขียน `compose.prod.yaml` ให้ `demo` แล้วทำ checklist ให้ครบ จดข้อที่ยังไม่ผ่านพร้อมเหตุผล
2. ทำการทดลอง deploy กับ rollback ในหัวข้อ 5 เอง จับเวลาที่เว็บใช้ไม่ได้ด้วย `while :; do curl -s -o /dev/null -w '%{http_code} ' http://127.0.0.1:8078/healthz; sleep 0.5; done`
3. เปิด container ที่พ่น log ไม่หยุด ตั้ง `--log-opt max-size=10k --log-opt max-file=2` ดูว่า `docker logs` ย้อนได้แค่ไหน แล้วลบ container
4. **ทำให้พัง:** แก้ healthcheck ของ `demo` ให้ผิด ดูว่า Docker ทำอะไรบ้าง และใครจะรู้
5. **ทำให้พัง:** เขียน `"max-file": 5` แบบไม่มีฟันหนู แล้วใช้ `dockerd --validate` จับ

## เช็กความเข้าใจ

1. server รัน Docker มาหนึ่งปี disk เต็ม ดูอะไรก่อน
2. แก้ `daemon.json` เรื่อง log แล้ว container เดิมยังโตไม่หยุด เพราะอะไร
3. container `unhealthy` มาสองชั่วโมงแต่ไม่ restart เพราะอะไร
4. ทำไมต้องใส่ `--wait` ใน script deploy
5. rollback image แล้วแอปยังพัง เป็นไปได้ไหม เพราะอะไร

<details><summary>เฉลย</summary>

1. log ที่ไม่จำกัดขนาดกับ image เก่า ดู `/var/lib/docker/containers` และ `docker system df`
2. มีผลเฉพาะ container ที่สร้างใหม่
3. restart policy ดูแค่ process จบ ไม่ดูผล healthcheck
4. ไม่ใส่แล้วจบด้วย 0 ทันทีที่เปิด แม้แอปจะตายในวินาทีถัดมา
5. ได้ เช่น รุ่นใหม่เปลี่ยนโครงสร้าง database ไปแล้ว หรือค่า config เปลี่ยน
</details>

## อ่านต่อ

[Compose in production](https://docs.docker.com/compose/how-tos/production/) · [Logging drivers](https://docs.docker.com/engine/logging/configure/) · [Start containers automatically](https://docs.docker.com/engine/containers/start-containers-automatically/) · [Live restore](https://docs.docker.com/engine/daemon/live-restore/)

[← 4.9](9-debug.md) · [สอบจบบท 4](../04-containers.md#สอบจบบท) · [ถัดไป: บท 5 CI/CD →](../05-cicd.md)
