# 4.9 แก้ปัญหา container

**จบตอนนี้ทำได้:** เจอ container พังแล้วไม่เดาสุ่ม มีลำดับการตรวจที่ใช้ได้ทุกครั้ง และอ่าน exit code กับข้อความ error แล้วรู้ว่าต้องไปดูที่ไหน

**เวลา:** ประมาณ 2 ชั่วโมง + โจทย์ซ่อม 1 ชั่วโมง · **ต้องรู้ก่อน:** 4.1–4.5

## 1. หลักคิดก่อนคำสั่ง

คนที่แก้ปัญหาเร็วไม่ได้รู้คำตอบมากกว่า แต่ **ตัดความเป็นไปได้ทิ้งเร็วกว่า** ทุกคำสั่งที่พิมพ์ควรตอบคำถามหนึ่งข้อ และเปลี่ยนทีละอย่าง สิ่งที่เสียเวลาที่สุดคือลบทุกอย่างแล้วเริ่มใหม่ เพราะถึงจะหายก็ไม่รู้ว่าเพราะอะไร และจะกลับมาอีก

เริ่มจากถามว่าพังช่วงไหน

```mermaid
flowchart TD
  A[มีปัญหา] --> B{build ผ่านไหม}
  B -- ไม่ --> B1[อ่าน error ล่างขึ้นบน<br/>ตอน 4.6 หัวข้อ 9]
  B -- ผ่าน --> C{container เปิดอยู่ไหม<br/>docker ps -a}
  C -- Created --> C1[เปิดไม่ขึ้น<br/>port ชน หรือคำสั่งผิด]
  C -- Exited --> C2[ดู exit code + logs]
  C -- Restarting --> C3[พังวน ดู logs]
  C -- Up --> D{เรียกใช้ได้ไหม}
  D -- ไม่ได้ --> D1[network และ address<br/>ตอน 4.4 หัวข้อ 7]
  D -- ได้ แต่ช้าหรือผิด --> D2[stats, logs, exec]
```

## 2. ห้าคำสั่ง ตามลำดับ

```bash
docker ps -a                    # 1. สถานะและ exit code
docker logs --tail 50 <ชื่อ>     # 2. แอปบอกอะไรก่อนตาย
docker inspect <ชื่อ>            # 3. ค่าที่ใช้จริงตรงกับที่คิดไหม
docker exec -it <ชื่อ> sh        # 4. เข้าไปดู (ต้องเปิดอยู่)
docker events --since 10m --until 0s   # 5. Docker ทำอะไรกับมันบ้าง
```

ข้อ 1 กับ 2 แก้ได้เกินครึ่ง อย่าข้ามไป `exec` ทันที

ข้อ 3 มีประโยชน์กว่าที่คิด ปัญหา "ตั้งค่าแล้วไม่มีผล" มักเป็นเพราะ container ที่รันอยู่ไม่ได้ใช้ค่านั้น

```bash
docker inspect app -f '{{.Config.Image}}'                                  # รันเวอร์ชันไหน
docker inspect app -f '{{range .Config.Env}}{{println .}}{{end}}'          # ตัวแปรจริง
docker inspect app -f '{{json .Mounts}}'                                   # mount จริง
docker inspect app -f '{{.State.ExitCode}} {{.State.OOMKilled}} {{.State.Error}}'
```

## 3. Exit code

| Code | ความหมาย | ไปดูที่ |
|---|---|---|
| `0` | จบตามปกติ | โปรแกรมหลักควรทำงานค้างหรือเปล่า |
| `1`, `2`, ... | แอปจบเองพร้อม error | `docker logs` |
| `125` | Docker ทำตามคำสั่งไม่ได้ ยังไม่ทันเปิดแอป | ข้อความ error ของ Docker |
| `126` | เจอไฟล์ แต่รันไม่ได้ | สิทธิ์ `chmod +x` |
| `127` | หาคำสั่งไม่เจอ | สะกดผิด หรือไม่ได้ติดตั้งใน image |
| `137` | ถูก SIGKILL (128+9) | memory เกิน หรือปิดไม่ทัน |
| `139` | SIGSEGV (128+11) | โปรแกรมแตะ memory ผิดที่ มักเป็น library ที่ compile มา |
| `143` | ถูก SIGTERM (128+15) | มีคนสั่งหยุด ปกติ |

ทดลองให้เห็นทุกแบบ

```console
$ docker run --rm alpine nosuchcmd; echo rc=$?
docker: Error response from daemon: ... exec: "nosuchcmd": executable file not found in $PATH
rc=127
$ docker run --rm -v /etc/hostname:/f alpine /f; echo rc=$?
docker: Error response from daemon: ... exec: "/f": permission denied
rc=126
$ docker run --rm --badflag alpine; echo rc=$?
unknown flag: --badflag
rc=125
```

error ของ runc ยาวมาก ให้ **อ่านจากท้าย** ส่วนหน้าที่เหมือนกันทุกครั้ง (`failed to create task for container: failed to create shim task: OCI runtime create failed: ...`) ข้ามได้

### 137 มีสองสาเหตุ

```bash
docker inspect <ชื่อ> -f '{{.State.OOMKilled}}'
```

- `true` memory เกินเพดาน เพิ่มเพดานหรือหาว่าอะไรรั่ว
- `false` ถูก kill หลัง `stop` ไม่ทัน 10 วินาที, มีคน `docker kill` หรือ memory **ของทั้งเครื่อง** หมดแล้ว kernel เลือกตัวนี้ ดูกรณีหลังจาก `sudo dmesg | grep -i oom`

## 4. กรณีศึกษา: container ตายทันที

```console
$ docker run -d --name cr my-app
3da51688a973...
$ docker exec -it cr sh
Error response from daemon: container 3da51688a973... is not running
```

`exec` ใช้ไม่ได้เพราะตายไปแล้ว อย่าเพิ่งลบ **container ที่ตายแล้วยังเก็บหลักฐานไว้**

```console
$ docker ps -a --filter name=cr --format '{{.Status}}'
Exited (2) 5 seconds ago
$ docker logs cr
config missing
```

ได้คำตอบแล้ว สมมติว่า log ว่างเปล่า ยังมีอีกสี่ทาง

**ทาง 1: เปิดแบบเห็นหน้าจอ** เอา `-d` ออก บางข้อความหายไปเพราะไม่ทันออก

**ทาง 2: เปิด shell แทนแอป** แล้วพิมพ์คำสั่งของแอปเองทีละขั้น

```bash
docker run --rm -it --entrypoint sh my-app
```

ใส่ `-e`, `-v` และ `--network` ให้เหมือนของเดิม ไม่อย่างนั้นกำลังดูคนละสถานการณ์ ปัญหาอาจหายไปเพราะเราไม่ได้ส่งค่าที่ทำให้พัง

**ทาง 3: ดึงไฟล์ออกมาจากตัวที่ตายแล้ว**

```bash
docker cp cr:/app/error.log .
docker diff cr                  # มันเขียนไฟล์อะไรไว้บ้างก่อนตาย
```

**ทาง 4: แช่แข็งซากแล้วเปิดเข้าไปดู**

```console
$ docker commit cr cr-debug
$ docker run --rm -it --entrypoint sh cr-debug
```

ได้ระบบไฟล์ ณ ตอนที่ตาย ใช้เพื่อสืบสวนเท่านั้น อย่าเอา image นี้ไปใช้จริง

## 5. กรณีศึกษา: image ไม่มี shell

```console
$ docker exec slim sh
OCI runtime exec failed: exec failed: unable to start container process: exec: "sh": executable file not found in $PATH
```

image แบบ `scratch` หรือ distroless ไม่มีอะไรให้เข้าไป ใช้เครื่องมือจาก image อื่นแล้วยืนใน namespace เดียวกัน

```console
$ docker run --rm --pid container:slim --network container:slim alpine \
    sh -c 'ps; wget -qO- http://127.0.0.1:8080'
PID   USER     TIME  COMMAND
    1 10001     0:00 /hello
   18 root      0:00 sh -c ps; wget -qO- http://127.0.0.1:8080
   24 root      0:00 ps
hello from linux/amd64
```

เห็น process ของแอป และเรียก `127.0.0.1` ของมันได้ ระบบไฟล์ของแอปอยู่ที่ `/proc/1/root` (ถ้าแอปรันเป็นผู้ใช้อื่น อาจต้องใช้สิทธิ์ `--cap-add SYS_PTRACE`) Kubernetes ทำสิ่งเดียวกันด้วย `kubectl debug`

## 6. กรณีศึกษา: พังวน

```console
$ docker ps -a --format 'table {{.Names}}\t{{.Status}}'
NAMES     STATUS
loop      Restarting (1) 7 seconds ago
$ docker inspect loop -f 'restarts={{.RestartCount}} exit={{.State.ExitCode}}'
restarts=8 exit=1
```

`Restarting` มาจาก `--restart always` เปิด ตาย เปิดใหม่ `docker ps` อาจแสดง `Up 2 seconds` ในจังหวะที่มองพอดี ทำให้นึกว่าปกติ ดู `RestartCount` แน่กว่า

log ของทุกรอบต่อกันอยู่ใน container เดียว ใส่ `-t` เพื่อแยกรอบ

```bash
docker logs -t --tail 30 loop
docker update --restart no loop      # หยุดวงก่อน แล้วค่อยสืบ
```

## 7. กรณีศึกษา: เปิดอยู่แต่ช้า

```bash
docker stats --no-stream
```

- **CPU ติดเพดาน** เช่น จำกัด 0.5 แล้วขึ้น 50% ค้าง แอปกำลังถูกสั่งหยุดรอ
- **Memory ใกล้เพดาน** บางภาษาใช้เวลาไปกับการเก็บกวาด memory แทนการทำงาน
- **ทั้งคู่ต่ำ** แอปกำลังรอคนอื่น เช่น database ดู log ของปลายทางต่อ

ตรวจจำนวนครั้งที่ถูกสั่งหยุดรอได้จาก `docker exec app cat /sys/fs/cgroup/cpu.stat` (cgroup v2) ช่อง `nr_throttled` ที่เพิ่มขึ้นเรื่อย ๆ คือคำตอบ

## 8. แก้แล้วไม่เปลี่ยน

อาการที่ทำให้สงสัยตัวเอง ไล่ตามนี้

1. build ใหม่หรือยัง → `docker compose up -d --build`
2. container ใช้ image ตัวใหม่หรือยัง เทียบสองค่านี้

```bash
docker inspect app -f '{{.Image}}'
docker image inspect my-app:dev -f '{{.Id}}'
```

3. ใช้ `docker restart` หรือเปล่า มันเปิดตัวเดิม ไม่ได้เอา image ใหม่
4. มี volume หรือ bind mount บังไฟล์อยู่ไหม ([4.3 หัวข้อ 5](3-data.md#5-mount-บังของเดิม))
5. server ดึง tag เดิมที่เคยมีอยู่แล้วหรือเปล่า `docker run` **ไม่เช็ก registry** ถ้ามี image ชื่อนั้นในเครื่อง ต้อง `docker pull` หรือ `--pull always`
6. browser cache ลอง `curl`

## 9. Disk เต็ม

```bash
docker system df                 # image, container, volume, build cache
docker system df -v              # แยกรายตัว
sudo du -sh /var/lib/docker/containers/*/ | sort -h | tail -5    # log
```

log **ไม่อยู่ใน** `docker system df` ถ้าตัวเลขไม่ลงตัว ให้สงสัย log ก่อน แก้ถาวรใน[ตอน 4.10](10-production.md)

อย่าลบไฟล์ใน `/var/lib/docker` เอง ใช้คำสั่ง `prune` และอย่าสั่ง `docker system prune -a --volumes` บน server โดยไม่อ่านว่ามันจะลบอะไร

## 10. ตารางอาการ

| อาการ | สาเหตุที่พบบ่อย | บท |
|---|---|---|
| `Cannot connect to the Docker daemon` | daemon ไม่ทำงาน หรือ `DOCKER_HOST` ชี้ผิดที่ | 4.1 |
| `permission denied ... docker.sock` | ไม่อยู่ในกลุ่ม `docker` หรือยังไม่ได้ login ใหม่ | 4.1 |
| `port is already allocated` | มีโปรแกรมอื่นใช้ port | 4.1 |
| ปิดทันทีด้วย exit 0 | โปรแกรมหลักจบ หรือแอปแยกตัวไปทำงานเบื้องหลัง | 4.1 |
| หยุดช้า 10 วินาที | PID 1 ไม่รับ SIGTERM | 4.2 |
| log ว่างทั้งที่แอปทำงาน | เขียนลงไฟล์ หรือ buffer ของ Python | 4.1 |
| เข้าเว็บไม่ได้ แต่ `docker ps` ปกติ | ฟังที่ `127.0.0.1`, เลข port สลับ | 4.4 |
| ต่อ database ไม่ได้ | `localhost`, คนละ network, ยังไม่พร้อม | 4.4, 4.5 |
| `permission denied` ตอนเขียนไฟล์ | UID ไม่ตรงกับเจ้าของ | 4.3 |
| ข้อมูลหาย | ไม่มี volume, ชื่อ volume ผิด, mount ผิด path | 4.3 |
| `exec format error` | CPU ไม่ตรง | 4.6 |
| `no such file or directory` ทั้งที่มีไฟล์ | CRLF หรือขาด library | 4.6 |
| ตัวแปรไม่เข้า container | `.env` ไม่ได้ส่งให้ container | 4.5 |
| เมื่อวานใช้ได้ วันนี้ไม่ได้ โค้ดไม่เปลี่ยน | tag ลอยชี้ไปของใหม่ | 4.7 |

## โจทย์ซ่อม

ความรู้ในตอนนี้จะติดตัวก็ต่อเมื่อได้ซ่อมเอง ทำ [โจทย์ 6 ข้อ](../../labs/docker/drills) ข้อละไม่เกิน 10 นาที ก่อนเปิดเฉลยให้เขียนสามบรรทัด

1. อาการคืออะไร (สิ่งที่เห็น ไม่ใช่สิ่งที่เดา)
2. คำสั่งไหนทำให้รู้สาเหตุ
3. จะป้องกันไม่ให้เกิดอีกอย่างไร

สามบรรทัดนี้คือ postmortem ฉบับย่อ และเป็นเรื่องเล่าที่ใช้ตอบคำถามสัมภาษณ์ "เล่าปัญหาที่เคยแก้" ได้

**เพิ่มเติม:** ให้เพื่อนทำ container พังแบบใดก็ได้ในตาราง แล้วจับเวลา

## เช็กความเข้าใจ

1. container ตายทันทีและ log ว่าง ทำอะไรต่อ
2. exit 137 แต่ `OOMKilled` เป็น `false` เป็นไปได้กี่แบบ
3. push image ใหม่ชื่อเดิมแล้ว server ยังรันของเก่า เพราะอะไร
4. ทำไมไม่ควรลบ container ที่พังทันที
5. `docker system df` บอกว่าใช้ 5 GB แต่ disk หายไป 50 GB สงสัยอะไร

<details><summary>เฉลย</summary>

1. ดู exit code แล้วเปิดแบบไม่มี `-d` ถ้ายังไม่รู้ ใช้ `--entrypoint sh` พร้อมค่าตั้งเดิม แล้วพิมพ์คำสั่งเอง
2. ปิดไม่ทันหลัง `stop`, มีคน `kill`, หรือ memory ของทั้งเครื่องหมด
3. `docker run` ใช้ image ในเครื่องถ้ามีชื่อนั้นแล้ว ต้อง pull ก่อน ทางที่ดีคือใช้ tag ไม่ซ้ำ
4. log, ไฟล์ และ exit code หายไปด้วย
5. log ของ container ที่ไม่จำกัดขนาด
</details>

## อ่านต่อ

[Troubleshooting the daemon](https://docs.docker.com/engine/daemon/troubleshoot/) · [docker container run: exit status](https://docs.docker.com/engine/containers/run/#exit-status) · [docker logs](https://docs.docker.com/reference/cli/docker/container/logs/)

[← 4.8](8-internals.md) · [ถัดไป: 4.10 ระบบจริง →](10-production.md)
