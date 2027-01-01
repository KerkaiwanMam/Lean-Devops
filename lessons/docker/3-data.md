# 4.3 เก็บข้อมูลให้อยู่รอด

**จบตอนนี้ทำได้:** เลือกที่เก็บข้อมูลถูกแบบ เปิด database ที่ข้อมูลไม่หายเมื่อลบ container แก้ `permission denied` ได้ตรงจุด และสำรองกับกู้คืนเป็น

**เวลา:** ประมาณ 2 ชั่วโมงรวมแบบฝึก · **ต้องรู้ก่อน:** [4.1 หัวข้อ 7](1-run.md#7-แก้ไฟล์ข้างใน-แล้วอะไรหายเมื่อไร)

## 1. ทำไมต้องมีเรื่องนี้

ตอน 4.1 เราเห็นแล้วว่าไฟล์ที่เขียนใน container อยู่ใน **ชั้นเขียนได้** และหายไปเมื่อ `docker rm` ขณะเดียวกัน การทำงานกับ container คือการลบแล้วสร้างใหม่ตลอดเวลา ทุกครั้งที่ deploy เวอร์ชันใหม่ container เก่าถูกทิ้ง

สองข้อนี้ขัดกันทันทีที่มี database คำตอบคือ **แยกอายุของข้อมูลออกจากอายุของ container** โดยเจาะช่องให้โฟลเดอร์หนึ่งใน container ชี้ไปที่เก็บข้างนอก เรียกว่า **mount** มีสามแบบ

```mermaid
flowchart LR
  subgraph c[container]
    p1["/var/lib/postgresql"]
    p2["/app"]
    p3["/scratch"]
  end
  p1 --> v[(Volume<br/>Docker ดูแล)]
  p2 --> b[Bind mount<br/>โฟลเดอร์ของเรา]
  p3 --> t[tmpfs<br/>ใน memory]
```

| แบบ | ข้อมูลอยู่ที่ไหน | ใช้เมื่อ |
|---|---|---|
| **Volume** | พื้นที่ที่ Docker จัดการ | database และทุกอย่างที่ต้องอยู่ต่อ |
| **Bind mount** | โฟลเดอร์ที่เราระบุบนเครื่องแม่ | แก้โค้ดแล้วเห็นผลทันที, ส่งไฟล์ config เข้าไป |
| **tmpfs** | memory หายเมื่อหยุด | ไฟล์ชั่วคราว, ข้อมูลที่ไม่อยากให้แตะ disk |

Docker แนะนำ volume เป็นหลักสำหรับข้อมูลที่ต้องคงอยู่ เพราะไม่ผูกกับโครงสร้างโฟลเดอร์ของเครื่องแม่ สำรองง่าย และเร็วกว่าการเขียนลงชั้นเขียนได้ ([volumes](https://docs.docker.com/engine/storage/volumes/))

## 2. Volume

```console
$ docker volume create notes
notes
$ docker run --rm -v notes:/data alpine sh -c 'echo hello > /data/a.txt'
$ docker run --rm -v notes:/data alpine cat /data/a.txt
hello
```

`-v notes:/data` อ่านว่า "เอา volume ชื่อ `notes` ไปวางที่ `/data`" container ตัวแรกเขียนไฟล์แล้วถูกลบไปเพราะ `--rm` ตัวที่สองซึ่งเป็นคนละตัวยังอ่านได้ ข้อมูลจึงไม่ได้อยู่ใน container ทั้งคู่

```console
$ docker volume inspect notes
[
    {
        "CreatedAt": "2027-01-01T11:35:17Z",
        "Driver": "local",
        "Mountpoint": "/var/lib/docker/volumes/notes/_data",
        "Name": "notes",
        ...
    }
]
```

`Mountpoint` คือที่อยู่จริงบน disk ดูได้ด้วย `sudo` แต่ **อย่าแก้ตรงนั้น** ให้เข้าผ่าน container เสมอ บน Docker Desktop path นี้อยู่ใน VM จึงหาไม่เจอบนเครื่องเรา

### เขียนชื่อผิดไม่มี error

`-v note:/data` (ลืม s) จะได้ volume ใหม่ที่ว่างเปล่าเงียบ ๆ เพราะ Docker สร้างให้เองถ้ายังไม่มี ถ้าเปิด database แล้วข้อมูล "หาย" ให้ดู `docker volume ls` ก่อน ข้อมูลมักอยู่ใน volume อีกชื่อ

### Volume ไม่มีชื่อ

image ของ database มักประกาศ `VOLUME` ไว้ใน Dockerfile ถ้าเราลืมใส่ `-v` Docker จะสร้าง volume ชื่อสุ่มให้

```console
$ docker run -d --name anon -e POSTGRES_PASSWORD=x postgres:18-alpine
$ docker inspect anon -f '{{range .Mounts}}{{.Type}} {{.Name}} {{.Destination}}{{end}}'
volume 21d7d957e2db63f499bfb64672e86d9f82a2a84c4239fa75b224f4843d69a641 /var/lib/postgresql
```

เรียกว่า **anonymous volume** เมื่อ `docker rm anon` แล้วสร้างใหม่ จะได้ชื่อสุ่มอันใหม่ที่ว่างเปล่า ข้อมูลเดิมยังอยู่บน disk แต่หายากว่าอันไหน และสะสมจน disk เต็ม จึงต้อง **ตั้งชื่อเองเสมอ** ถ้าต้องการลบไปพร้อม container ใช้ `docker rm -v`

## 3. ลองกับ PostgreSQL จริง

```bash
docker run -d --name pg -e POSTGRES_PASSWORD=pw \
  -v pgdata:/var/lib/postgresql postgres:18-alpine
```

ใส่ข้อมูล ลบ container แล้วสร้างใหม่

```console
$ docker exec pg psql -U postgres -c 'CREATE TABLE t(x int)' -c 'INSERT INTO t VALUES (42)'
CREATE TABLE
INSERT 0 1
$ docker rm -f pg
$ docker run -d --name pg -e POSTGRES_PASSWORD=other -v pgdata:/var/lib/postgresql postgres:18-alpine
$ docker exec pg psql -U postgres -tc 'SELECT * FROM t'
 42
```

ข้อมูลอยู่ครบ ตัวอย่างนี้มีกับดักสองข้อที่เจอกันทุกทีม

### กับดัก 1: เปลี่ยนรหัสผ่านแล้วไม่เปลี่ยน

รอบสองเราส่ง `POSTGRES_PASSWORD=other` ลองเข้าจาก container อื่นใน network เดียวกันด้วยรหัสใหม่ (ทดสอบแยกด้วยรหัส `first` แล้วเปลี่ยนเป็น `second`)

```text
psql: error: connection to server at "pg" (172.19.0.2), port 5432 failed: FATAL:  password authentication failed for user "postgres"
```

รหัส **เดิม** กลับเข้าได้ ดู log จะเข้าใจ

```text
PostgreSQL Database directory appears to contain a database; Skipping initialization
```

ตัวแปร `POSTGRES_PASSWORD`, `POSTGRES_DB` และ script เริ่มต้นใช้ **เฉพาะครั้งแรกที่ volume ยังว่าง** หลังจากนั้นรหัสอยู่ใน database แล้ว ต้องเปลี่ยนด้วย `ALTER USER`

> ระวังตอนทดสอบ: เข้าด้วย `docker exec` หรือจาก `127.0.0.1` ใน container เดียวกัน image นี้ไม่ถามรหัส จึงดูเหมือนรหัสใหม่ใช้ได้ ต้องลองจาก container อื่น

### กับดัก 2: path เปลี่ยนตามเวอร์ชัน

ตัวอย่างในเน็ตส่วนใหญ่เขียน `/var/lib/postgresql/data` ใช้กับ image รุ่น 18 ขึ้นไปแล้วไม่ยอมเปิด

```text
Error: in 18+, these Docker images are configured to store database data in a
       format which is compatible with "pg_ctlcluster" (specifically, using
       major-version-specific directory names).
       ...
         /var/lib/postgresql/data (unused mount/volume)
```

รุ่น 18 ต้อง mount ที่ `/var/lib/postgresql` บทเรียนคือ **อ่านหน้า image บน Docker Hub ของเวอร์ชันที่ใช้** ทุกครั้งที่เปลี่ยน major version และการอัปเกรด major version ต้องย้ายข้อมูลด้วย `pg_upgrade` หรือ dump กับ restore เปลี่ยนแค่ tag ไม่ได้

## 4. Bind mount

```bash
docker run --rm -v "$PWD/src:/app" python:3.13-slim ls /app
```

Docker แยก volume กับ bind mount จาก **ตัวหน้า** ถ้าขึ้นต้นด้วย `/` หรือ `.` คือโฟลเดอร์ ถ้าเป็นคำเฉย ๆ คือชื่อ volume

เหมาะกับงานพัฒนา แก้ไฟล์ในเครื่องแล้ว container เห็นทันทีโดยไม่ต้อง build ใหม่ แต่ในระบบจริงไม่ควร mount โค้ดเข้าไป เพราะ image จะไม่ใช่ตัวแทนของสิ่งที่รันอยู่อีกต่อไป

### พิมพ์ path ผิด ได้โฟลเดอร์ว่าง

```console
$ docker run --rm -v "$PWD/typo:/data" alpine ls -la /data
total 8
drwxr-xr-x    2 root     root          4096 Jan  1 11:35 .
drwxr-xr-x    1 root     root          4096 Jan  1 11:35 ..
$ ls -ld typo
drwxr-xr-x 2 root root 4096 Jan  1 11:35 typo
```

ไม่มี error แถมสร้างโฟลเดอร์ `typo` ที่เป็นของ root ไว้ในเครื่องเรา อาการยอดฮิตของข้อนี้คือ mount ไฟล์ `nginx.conf` ที่สะกดผิด แล้วได้ **โฟลเดอร์** ชื่อ `nginx.conf` แทน ใช้ `--mount` จะหยุดให้ทันที

```console
$ docker run --rm --mount type=bind,src="$PWD/typo2",dst=/data alpine ls /data
docker: Error response from daemon: invalid mount config for type "bind": bind source path does not exist: .../typo2
```

`--mount` ยาวกว่าแต่อ่านง่ายและปลอดภัยกว่า เหมาะกับ script ส่วน `-v` เหมาะกับพิมพ์มือ

### ให้เข้าถึงน้อยที่สุด

โดยค่าเริ่มต้น container **เขียนและลบ** ไฟล์ในโฟลเดอร์ของเราได้ ใส่ `:ro` เมื่อแค่ต้องอ่าน

```console
$ docker run --rm -v "$PWD/out:/out:ro" alpine touch /out/x
touch: /out/x: Read-only file system
```

บน Fedora หรือ RHEL ที่เปิด SELinux อาจเจอ `permission denied` ทั้งที่สิทธิ์ถูก ให้เติม `:z` (ใช้ร่วมกันหลาย container) หรือ `:Z` (ตัวเดียว) อย่าใช้ `:Z` กับโฟลเดอร์ของระบบ เช่น `/home` หรือ `/usr` เพราะจะทำให้เครื่องแม่ใช้งานไม่ได้ ([bind mounts](https://docs.docker.com/engine/storage/bind-mounts/))

## 5. Mount บังของเดิม

ถ้าโฟลเดอร์ปลายทางใน image มีไฟล์อยู่แล้ว ผลต่างกันตามชนิด

```console
$ docker run --rm -v "$PWD/empty:/usr/share/nginx/html" nginx:alpine ls -A /usr/share/nginx/html
$ docker run --rm -v site:/usr/share/nginx/html nginx:alpine true
$ docker run --rm -v site:/x alpine ls /x
50x.html
index.html
```

- **Bind mount** บังทันที ของเดิมมองไม่เห็น บรรทัดแรกจึงว่างเปล่า
- **Volume ที่ว่าง** ถูกเติมด้วยไฟล์จาก image ก่อน จึงเห็น `index.html`
- **Volume ที่มีของแล้ว** บังเหมือน bind mount

ข้อสุดท้ายทำให้งงบ่อย อัปเดต image ที่มีหน้าเว็บใหม่ แต่ยังเห็นหน้าเก่า เพราะ volume ถูกเติมตั้งแต่ครั้งแรกและไม่เติมซ้ำ **อย่าเอา volume ไปวางทับโค้ดหรือไฟล์ที่มากับ image**

อีกอาการคือ mount โค้ดทับ `/app` แล้ว `node_modules` ที่ติดตั้งไว้หายไป แก้โดยวาง volume ซ้อนเฉพาะโฟลเดอร์นั้น

```bash
docker run -v "$PWD:/app" -v /app/node_modules my-node-app
```

## 6. Permission denied

ปัญหาที่พบบ่อยที่สุดของเรื่องนี้ เข้าใจหลักข้อเดียวจะแก้ได้ทุกแบบ **Linux ตัดสินจากเลขผู้ใช้ (UID) ไม่ใช่ชื่อ และ container ใช้เลขชุดเดียวกับเครื่องแม่**

หลักฐานที่เห็นแล้วขำ nginx ใน container รันเป็นผู้ใช้ชื่อ `nginx` แต่ `docker top` ซึ่งแปลชื่อจากเครื่องแม่แสดงว่า

```text
redis               16565               16519     nginx: worker process
```

เพราะทั้งสองฝั่งใช้ UID 101 เหมือนกัน บนเครื่องแม่เลขนี้บังเอิญเป็นของ `redis` kernel สนใจแค่ 101

### กรณี 1: bind mount

โฟลเดอร์ `out` เป็นของ UID 1000 (ผู้ใช้ปกติคนแรกของเครื่อง)

```console
$ ls -ldn out
drwxr-xr-x 2 1000 1000 4096 Jan  1 11:35 out
$ docker run --rm -v "$PWD/out:/out" --user 10001 alpine touch /out/f
touch: /out/f: Permission denied
$ docker run --rm -v "$PWD/out:/out" alpine touch /out/by-root
$ docker run --rm -v "$PWD/out:/out" --user 1000:1000 alpine touch /out/by-me
$ ls -ln out
-rw-r--r-- 1 1000 1000 0 Jan  1 11:35 by-me
-rw-r--r-- 1    0    0 0 Jan  1 11:35 by-root
```

10001 ไม่ใช่เจ้าของจึงเขียนไม่ได้ root เขียนได้ แต่ทิ้งไฟล์ของ root ไว้ในเครื่องเรา ทางที่ถูกคือรันด้วยเลขเดียวกับเจ้าของ

```bash
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD/out:/out" alpine touch /out/file
```

### กรณี 2: volume ใหม่

```console
$ docker run --rm -v fresh:/data --user 10001 alpine touch /data/f
touch: /data/f: Permission denied
```

volume ใหม่เป็นของ root ใช้ความรู้จากหัวข้อ 5 volume ที่ว่างรับไฟล์ **พร้อมเจ้าของ** จาก image มาด้วย เราจึงเตรียมโฟลเดอร์ไว้ใน Dockerfile

```dockerfile
FROM alpine
RUN mkdir /data && chown 10001 /data
USER 10001
```

```console
$ docker run --rm -v fresh2:/data own sh -c 'touch /data/f && ls -ln /data'
-rw-r--r--    1 10001    0                0 Jan  1 11:35 f
```

ได้ผลเฉพาะ volume ที่ยังว่าง ถ้าสร้างและมีของไปแล้ว แก้เจ้าของครั้งเดียวด้วย

```bash
docker run --rm -v mydata:/data alpine chown -R 10001 /data
```

**อย่าแก้ด้วย `chmod 777`** ทุกคนบนเครื่องจะเขียนทับได้ และกลบปัญหาจริงไว้ ส่วน Docker Desktop บน Mac และ Windows แปลงเจ้าของไฟล์ให้ ปัญหานี้จึงมักโผล่ครั้งแรกบน server

## 7. tmpfs

```console
$ docker run --rm --tmpfs /scratch:size=16m alpine df -h /scratch
Filesystem                Size      Used Available Use% Mounted on
tmpfs                    16.0M         0     16.0M   0% /scratch
```

อยู่ใน memory ทั้งหมด หายเมื่อ container หยุด ใช้คู่กับ `--read-only` ใน[ตอน 4.7](7-registry-security.md) ใส่ `size` เสมอ เพราะพื้นที่นี้นับรวมกับ memory ของ container

## 8. สำรองและกู้คืน

### ไฟล์ทั่วไป

ไม่มีคำสั่ง backup โดยตรง ใช้ container ชั่วคราวที่เห็นทั้ง volume และโฟลเดอร์ของเรา

```console
$ docker run --rm -v notes:/data:ro -v "$PWD":/backup alpine tar czf /backup/notes.tgz -C /data .
$ tar tzf notes.tgz
./
./a.txt
```

- `notes:/data:ro` อ่านอย่างเดียว กันพลาดทำต้นฉบับเสีย
- `-C /data .` เข้าไปที่ `/data` ก่อนแล้วค่อยเก็บ ไฟล์ข้างในจึงไม่มีคำว่า `data/` นำหน้า กู้ลงที่ไหนก็ได้

กู้เข้า volume **ใหม่** เสมอ อย่ากู้ทับของเดิมจนกว่าจะตรวจแล้วว่าใช้ได้

```console
$ docker run --rm -v notes2:/data -v "$PWD":/backup:ro alpine tar xzf /backup/notes.tgz -C /data
$ docker run --rm -v notes2:/data alpine cat /data/a.txt
hello
```

### Database ห้ามใช้วิธีข้างบนขณะเปิดอยู่

database เขียนหลายไฟล์ที่ต้องสอดคล้องกัน `tar` อ่านทีละไฟล์ระหว่างที่ไฟล์อื่นกำลังเปลี่ยน สิ่งที่ได้อาจเป็นครึ่งเก่าครึ่งใหม่และเปิดไม่ติด แย่ตรงที่จะรู้ตอนต้องใช้ ให้ใช้เครื่องมือของมันเอง

```bash
docker exec pg pg_dump -U postgres postgres > dump.sql
docker exec -i pg psql -U postgres restored < dump.sql
```

บรรทัดกู้ต้องมี `-i` ไม่อย่างนั้นข้อมูลไม่ถูกส่งเข้าไป (ตอน 4.1) และต้องสร้าง database ชื่อ `restored` ก่อนด้วย `createdb`

หลักที่ต้องยึด **backup ที่ไม่เคยลองกู้ ให้นับว่าไม่มี** และต้องเก็บไว้คนละเครื่อง

## 9. ลบ volume

```console
$ docker volume rm pgdata
Error response from daemon: remove pgdata: volume is in use - [f7ab663dbf10...]
```

Docker ไม่ให้ลบถ้ามี container อ้างถึงอยู่ **แม้จะปิดไปแล้ว** แต่ `docker volume prune -a` ลบทุกอันที่ไม่มี container อ้างถึง ถ้าคุณเพิ่ง `docker rm pg` เพื่อสร้างใหม่ แล้วมีคนสั่ง prune ในจังหวะนั้น ข้อมูลหายทันทีและกู้ไม่ได้

## แบบฝึก

1. เปิด PostgreSQL ใส่ข้อมูล สำรองด้วย `pg_dump` ลบทั้ง container และ volume แล้วกู้จนอ่านข้อมูลเดิมได้ จับเวลาทั้งหมด
2. พัฒนาเว็บ static ด้วย nginx โดย mount โฟลเดอร์ HTML แบบ `:ro` แก้ไฟล์แล้ว refresh ให้เห็นผล
3. สร้างสถานการณ์ volume บังหน้าเว็บเวอร์ชันใหม่ตามหัวข้อ 5 แล้วอธิบายให้เพื่อนฟัง
4. **ทำให้พัง:** เปลี่ยน `POSTGRES_PASSWORD` กับ volume เดิม พิสูจน์ว่ารหัสไม่เปลี่ยน แล้วเปลี่ยนให้สำเร็จด้วย `ALTER USER`
5. **โจทย์ซ่อม:** [drill ข้อ 4](../../labs/docker/drills)

## เช็กความเข้าใจ

1. เปิด database แล้วข้อมูลหาย ทั้งที่ใส่ `-v` ตรวจอะไรก่อน
2. volume ว่างกับ bind mount ว่าง วางทับโฟลเดอร์ที่มีไฟล์ ผลต่างกันอย่างไร
3. container รันเป็น 10001 เขียน volume ใหม่ไม่ได้ แก้ที่ไหน
4. ทำไม `tar` volume ของ database ที่เปิดอยู่จึงอันตราย
5. `docker volume prune -a` อันตรายตอนไหน

<details><summary>เฉลย</summary>

1. `docker volume ls` ดูว่าสะกดชื่อตรงไหม หรือเป็น anonymous volume แล้วดู `docker inspect` ว่า mount ไปที่ path ที่ database ใช้จริงหรือไม่
2. volume ว่างรับไฟล์จาก image มา bind mount บังจนเห็นว่าง
3. สร้างโฟลเดอร์และ `chown 10001` ใน Dockerfile ก่อน `USER` แล้วใช้ volume ที่ยังว่าง ถ้ามีของแล้วให้ `chown` ครั้งเดียวผ่าน container ชั่วคราว
4. ไฟล์เปลี่ยนระหว่างอ่าน ได้สำเนาที่ไม่สอดคล้องกัน
5. ตอนที่ container ของ database ถูกลบอยู่ชั่วคราว volume นับว่าไม่มีใครใช้
</details>

## อ่านต่อ

[Volumes](https://docs.docker.com/engine/storage/volumes/) · [Bind mounts](https://docs.docker.com/engine/storage/bind-mounts/) · [tmpfs](https://docs.docker.com/engine/storage/tmpfs/) · [postgres image](https://hub.docker.com/_/postgres)

[← 4.2](2-build.md) · [ถัดไป: 4.4 Network →](4-network.md)
