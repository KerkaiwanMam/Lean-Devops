# 4.8 ข้างใน Docker ทำงานอย่างไร

**จบตอนนี้ทำได้:** อธิบายได้ว่าเกิดอะไรขึ้นหลัง `docker run` โดยชี้ของจริงบนเครื่อง และใช้ความเข้าใจนั้นเดาสาเหตุปัญหาได้ถูก

**เวลา:** ประมาณ 2–3 ชั่วโมงรวมแบบฝึก · **ต้องรู้ก่อน:** [4.1](1-run.md) และ process จาก[บท 1](../01-linux.md)

ตอนก่อนหน้าสอนให้ใช้ ตอนนี้เปิดฝากระโปรงดู ต้องทำบน Linux จริงหรือ VM ถ้าใช้ Docker Desktop คำสั่งที่บอกว่า "บนเครื่องแม่" จะไม่เห็นอะไร เพราะ process อยู่ใน VM ที่ซ่อนไว้

## 1. Container ไม่มีอยู่จริง

kernel ของ Linux ไม่มีสิ่งที่ชื่อ "container" มีแค่ **process ธรรมดา** ที่ถูกใส่แว่นให้เห็นโลกแคบลง และถูกจำกัดว่าใช้ของได้เท่าไร Docker คือเครื่องมือที่ตั้งค่าทั้งหมดนี้ให้ในคำสั่งเดียว พิสูจน์ได้

```console
$ docker run -d --name ins --memory 64m --cpus 0.5 alpine sleep 600
$ docker inspect ins -f '{{.State.Pid}}'
22793
$ ps -o pid,ppid,args -p 22793
  PID  PPID COMMAND
22793 22768 sleep 600
```

`ps` บน **เครื่องแม่** เห็น `sleep 600` เหมือนโปรแกรมทั่วไป สั่ง `kill` ได้จากตรงนี้ ส่วนข้างในเห็นตัวเองเป็น PID 1 process เดียวกันแต่มีสองเลข

## 2. ใครทำอะไรหลัง `docker run`

ถามต่อว่าใครเป็นแม่ของ process นี้

```console
$ ps -o pid,ppid,args -p 22768
  PID  PPID COMMAND
22768     1 /usr/bin/containerd-shim-runc-v2 -namespace moby -id 7b731d6ca0ed...
```

ไม่ใช่ `dockerd` แต่เป็นโปรแกรมชื่อ shim เพราะงานถูกส่งต่อเป็นทอด ๆ

```mermaid
flowchart LR
  A[docker CLI] -- API --> B[dockerd]
  B --> C[containerd]
  C --> D[containerd-shim]
  D --> E[runc]
  E -- สร้างเสร็จแล้วจบไป --> F[process ของเรา]
  D -. เฝ้าดู .-> F
```

| ส่วน | หน้าที่ |
|---|---|
| **docker CLI** | แปลงคำสั่งที่พิมพ์เป็น API request |
| **dockerd** | ดูแล network, volume, build และรับ API |
| **containerd** | ดึงและเก็บ image ดูแลวงจรชีวิต container |
| **runc** | คุยกับ kernel เพื่อสร้าง container แล้วจบการทำงาน |
| **shim** | เฝ้า container หนึ่งตัว เก็บ exit code และรับ log |

แบ่งชั้นแบบนี้มีผลในชีวิตจริงสองข้อ

- **restart `dockerd` ได้โดย container ไม่ตาย** เพราะแม่ของมันคือ shim แต่ต้องเปิด `live-restore` ก่อน ([ตอน 4.10](10-production.md)) ค่าเริ่มต้น dockerd จะสั่งปิดทุกตัวก่อนตัวเองปิด
- **Kubernetes ไม่ต้องใช้ Docker** มันคุยกับ containerd ตรง ๆ image ที่เรา build ใช้ได้เหมือนเดิม เพราะทุกตัวทำตามมาตรฐาน **OCI**

error ก็บอกชั้นได้ `OCI runtime create failed: runc create failed` แปลว่าผ่านมาถึง runc แล้ว ปัญหาอยู่ที่คำสั่งหรือค่าของ container ไม่ใช่ที่ Docker

## 3. Namespace: เห็นอะไรได้บ้าง

**Namespace** คือแว่น process ที่อยู่คนละ namespace เห็นของชนิดนั้นคนละชุด เทียบเลขของ container กับของ shell เรา

```console
$ sudo ls -l /proc/22793/ns
ipc -> ipc:[4026532303]
mnt -> mnt:[4026532301]
net -> net:[4026532305]
pid -> pid:[4026532304]
uts -> uts:[4026532302]
user -> user:[4026531837]
$ ls -l /proc/self/ns
ipc -> ipc:[4026531839]
mnt -> mnt:[4026531832]
net -> net:[4026531833]
pid -> pid:[4026531836]
uts -> uts:[4026531838]
user -> user:[4026531837]
```

ห้าตัวแรกเลขต่างกัน คือถูกแยก ตัวสุดท้าย **`user` เลขเดียวกัน คือไม่ถูกแยก** บรรทัดนี้คือเหตุผลทั้งหมดที่ root ใน container เป็น root คนเดียวกับเครื่องแม่

| Namespace | แยกอะไร | เห็นผลจาก |
|---|---|---|
| `pid` | รายการ process | `ps` เห็นแค่ของตัวเอง |
| `mnt` | ระบบไฟล์ | `/` เป็นของ image |
| `net` | การ์ด network, port, เส้นทาง | nginx สองตัวใช้ port 80 พร้อมกัน |
| `uts` | ชื่อเครื่อง | `hostname` เป็นรหัส container |
| `ipc` | memory ที่ใช้ร่วมระหว่าง process | |
| `user` | เลขผู้ใช้ | **ปกติไม่แยก** |

### สร้าง container เองโดยไม่ใช้ Docker

```console
$ sudo unshare --fork --pid --mount-proc --uts sh -c 'hostname inside; hostname; ps -o pid,args'
inside
    PID COMMAND
      1 sh -c hostname inside; hostname; ps -o pid,args
      4 ps -o pid,args
$ hostname
vm
```

`unshare` เปิดโปรแกรมใน namespace ใหม่ ข้างในเป็น PID 1 และเปลี่ยนชื่อเครื่องได้โดยเครื่องจริงไม่รู้สึก นี่คือ container แบบง่ายที่สุด Docker เพิ่มไฟล์จาก image, network และข้อจำกัดเข้าไป

เมื่อเข้าใจว่าเป็นแค่แว่น ก็เข้าใจตัวเลือกที่ดูแปลกได้

- `--network container:web` ใส่แว่น network อันเดียวกับ `web`
- `--pid host` ถอดแว่น process เห็นทั้งเครื่อง (ทดสอบแล้วเห็น 90 กว่าตัว แทนที่จะเห็น 1)
- `docker exec` เปิดโปรแกรมใหม่โดยใส่แว่นชุดเดิมของ container นั้น

## 4. Cgroup: ใช้ได้เท่าไร

namespace คุมว่า **เห็น** อะไร **cgroup** คุมว่า **ใช้** ได้เท่าไร ค่าจาก `--memory 64m --cpus 0.5` ถูกเขียนลงไฟล์ของ kernel ตรง ๆ

```console
$ docker run --rm --memory 64m --cpus 0.5 alpine \
    sh -c 'cat /sys/fs/cgroup/memory.max /sys/fs/cgroup/cpu.max'
67108864
50000 100000
```

`67108864` คือ 64 MB เป็น byte ส่วน `50000 100000` คือใช้ CPU ได้ 50 มิลลิวินาทีในทุก 100 มิลลิวินาที ครบโควตาแล้วต้องหยุดรอรอบถัดไป เรียกว่า **throttling**

> ตัวเลขชุดนี้มาจากเครื่องที่ใช้ cgroup v2 ซึ่งเป็นค่าเริ่มต้นของ Linux รุ่นใหม่ เครื่องที่ยังเป็น v1 จะขึ้น `No such file or directory` เพราะชื่อไฟล์ต่างกัน ตรวจด้วย `docker info -f '{{.CgroupVersion}}'`

| ตัวเลือก | เกินแล้ว |
|---|---|
| `--memory` | kernel ปิด process ทันที exit 137 |
| `--cpus` | ช้าลง ไม่มี error |
| `--pids-limit` | สร้าง process เพิ่มไม่ได้ |

```console
$ docker run --rm --pids-limit 20 alpine sh -c 'for i in $(seq 40); do sleep 5 & done; wait'
sh: line 0: can't fork: Resource temporarily unavailable
```

ข้อนี้กัน **fork bomb** คือโปรแกรมที่สร้างลูกไม่หยุดจนทั้งเครื่องค้าง

### กับดัก: แอปมองไม่เห็นเพดานของตัวเอง

```console
$ docker exec ins cat /proc/meminfo | head -1
MemTotal:       16473216 kB
$ docker exec ins nproc
4
```

container นี้ถูกจำกัดที่ 64 MB กับครึ่ง CPU แต่ถามระบบแล้วได้ 16 GB กับ 4 CPU เพราะ cgroup ไม่ใช่แว่น โปรแกรมที่ปรับตัวตามขนาดเครื่อง เช่น เปิด worker ตามจำนวน CPU หรือจอง cache เป็นสัดส่วนของ memory จะคำนวณผิดแล้วถูกปิด runtime รุ่นใหม่หลายตัวอ่านค่า cgroup เป็นแล้ว แต่ต้องตรวจเสมอ ไม่แน่ใจให้กำหนดจำนวนเองตรง ๆ

## 5. Capability: root ที่ถูกหั่น

Linux แบ่งอำนาจของ root เป็นชิ้นย่อยราว 40 ชิ้น Docker ให้มาแค่บางชิ้น

```console
$ docker run --rm alpine grep CapEff /proc/self/status
CapEff:	00000000a80425fb
$ capsh --decode=00000000a80425fb
0x00000000a80425fb=cap_chown,cap_dac_override,cap_fowner,cap_fsetid,cap_kill,cap_setgid,cap_setuid,
cap_setpcap,cap_net_bind_service,cap_net_raw,cap_sys_chroot,cap_mknod,cap_audit_write,cap_setfcap
```

14 ชิ้น ไม่มี `cap_sys_admin` ซึ่งเป็นชิ้นที่ทำได้แทบทุกอย่าง root ใน container จึงเปลี่ยนแม้แต่ชื่อเครื่องตัวเองไม่ได้

```console
$ docker run --rm alpine hostname x
hostname: sethostname: Operation not permitted
$ docker run --rm --privileged alpine grep -E 'CapEff|Seccomp:' /proc/self/status
CapEff:	000001fffeffffff
Seccomp:	0
```

`--privileged` ให้เกือบทุกชิ้น และ `Seccomp: 0` คือปิดตัวกรองคำสั่งของ kernel ด้วย (ปกติเป็น `2`) จึงแทบไม่เหลือการกั้น

## 6. Layer และ copy-on-write

image คือชั้นไฟล์ที่ซ้อนกัน เทียบ image ของเรากับ base

```console
$ docker image inspect python:3.13-slim -f '{{range .RootFS.Layers}}{{println .}}{{end}}'
sha256:5b1103265679...
sha256:2ab5c33abec0...
sha256:702a586d0b2f...
sha256:a99db21a9468...
$ docker image inspect m:2 -f '{{range .RootFS.Layers}}{{println .}}{{end}}'
sha256:5b1103265679...
sha256:2ab5c33abec0...
sha256:702a586d0b2f...
sha256:a99db21a9468...
sha256:cb6e8f6d4790...
sha256:1b070d75f233...
sha256:6b38148f1892...
sha256:6110a6baf3f4...
```

สี่ชั้นแรกเหมือนกันทุกตัวอักษร จึงเก็บบน disk **ชุดเดียว** มีแอป Python 10 ตัวบนเครื่อง ส่วนของ Python นับครั้งเดียว

ตอนเปิด container kernel ใช้ระบบไฟล์ชื่อ **OverlayFS** เอาทุกชั้นมาซ้อนให้เห็นเป็นโฟลเดอร์เดียว

```console
$ docker run --rm alpine mount | head -1
overlay on / type overlay (rw,relatime,lowerdir=.../snapshots/690/fs:.../snapshots/145/fs,upperdir=...)
```

```text
┌──────────────────────────┐
│ upperdir  ชั้นเขียนได้       │  ← ของ container ตัวนี้ตัวเดียว หายเมื่อ rm
├──────────────────────────┤
│ lowerdir  COPY app.py     │
│ lowerdir  RUN pip install │  ← อ่านอย่างเดียว ทุก container ใช้ร่วมกัน
│ lowerdir  python:3.13-slim│
└──────────────────────────┘
```

- **อ่าน** มองทะลุจากบนลงล่าง เจอชั้นไหนก่อนใช้อันนั้น
- **แก้** คัดลอกไฟล์ทั้งไฟล์ขึ้นมาชั้นบนก่อน แล้วแก้ที่สำเนา เรียกว่า **copy-on-write**
- **ลบ** วางไฟล์ป้ายไว้ชั้นบน ของเดิมยังอยู่ข้างล่าง ป้ายนี้มีจริง แตก image ใน[ตอน 4.6](6-advanced-build.md#3-ความลับตอน-build) แล้วเห็นชื่อ `.wh.key.txt` (whiteout)

ความเข้าใจนี้ตอบคำถามที่เคยต้องท่อง

| สงสัยว่า | เพราะ |
|---|---|
| เปิด 10 container ทำไมไม่กินที่ 10 เท่า | ชั้นล่างใช้ร่วมกัน เพิ่มแค่ชั้นเขียนได้บาง ๆ |
| `RUN rm` แล้วทำไม image ไม่เล็กลง | แค่วางป้าย |
| แก้ไฟล์ 1 GB ไปหนึ่ง byte ทำไมช้าครั้งแรก | คัดลอกทั้งไฟล์ขึ้นมาก่อน |
| ทำไม database ต้องอยู่ใน volume | volume ไม่ผ่านระบบนี้ จึงเร็วกว่าและไม่หายไปกับ container |

Docker Engine 29 ที่ติดตั้งใหม่ให้ containerd เป็นคนเก็บ image โดยเก็บ **ทั้งแบบบีบอัดและแบบแตกแล้ว** จึงใช้ disk มากกว่ารุ่นเก่า และ `docker images` แสดงสองช่อง เครื่องที่อัปเกรดมายังใช้แบบเดิม ([containerd image store](https://docs.docker.com/engine/storage/containerd/))

## 7. ใน image มีอะไร

```console
$ docker save alpine | tar t | head -4
blobs/
blobs/sha256/
blobs/sha256/19992df94a42...
blobs/sha256/3110d30f97bb...
```

image คือกองไฟล์ที่ชื่อเป็นลายนิ้วมือของเนื้อหาตัวเอง มีสี่ชนิด

1. **Layer** ไฟล์ tar บีบอัดทีละชั้น
2. **Config** JSON ที่เก็บ `CMD`, `ENV`, `USER` และประวัติการ build ความลับใน `ENV` จึงอ่านได้เสมอ
3. **Manifest** รายการว่า image นี้ประกอบด้วย config ไหนและ layer ไหน
4. **Index** สารบัญของ manifest แยกตาม CPU

```console
$ docker buildx imagetools inspect alpine:3
MediaType: application/vnd.oci.image.index.v1+json
Digest:    sha256:deacde40308b...
Manifests:
  Name:        ...@sha256:4982316723c1...
  Platform:    linux/amd64
  ...
```

digest คำนวณจากเนื้อหา แก้ byte เดียวที่ชั้นไหนก็ตาม เลขเปลี่ยนต่อกันขึ้นมาถึงบนสุด จึงปลอมไม่ได้

## 8. PID 1 มีกฎพิเศษ

kernel ปฏิบัติกับ PID 1 ต่างจากคนอื่นสองข้อ เพราะปกติมันคือโปรแกรมที่ดูแลทั้งระบบ

### ข้อ 1: สัญญาณที่ไม่ได้เขียนรับไว้ จะถูกเมิน

process ธรรมดาได้ SIGTERM โดยไม่เขียนรับไว้ kernel จะปิดให้ แต่ PID 1 จะ **ไม่เกิดอะไรขึ้น**

### ข้อ 2: ต้องเก็บลูกที่ตายแล้ว

process ที่จบแล้วยังค้างชื่อไว้จนกว่าแม่จะมารับผล ระหว่างนั้นเรียกว่า **zombie** ถ้าแม่ตายไปก่อน ลูกจะถูกยกให้ PID 1 ซึ่งต้องรับผลแทน แอปทั่วไปไม่รู้ว่ามีหน้าที่นี้

```console
$ docker run --rm --pid container:zo alpine ps -o pid,stat,args
PID   STAT COMMAND
    1 S    python -c ...
    9 Z    [sleep]
   12 Z    [sleep]
   15 Z    [sleep]
```

`Z` คือ zombie ไม่กิน memory แต่กินเลข process ไปเรื่อย ๆ จนเปิดโปรแกรมใหม่ไม่ได้

### `--init` ทำทั้งสองหน้าที่แทน

Docker แทรกโปรแกรมเล็ก ๆ ชื่อ tini เป็น PID 1 คอยส่งต่อสัญญาณและเก็บ zombie รันโปรแกรมเดิมอีกครั้งด้วย `--init`

```console
PID   STAT COMMAND
    1 S    /sbin/docker-init -- python -c ...
    7 S    python -c ...
```

zombie หายหมด และหยุดได้ทันที

| คำสั่ง | เวลาหยุด | exit code |
|---|---|---|
| `docker run alpine sleep 1000` | 10.1 วินาที | 137 |
| `docker run --init alpine sleep 1000` | 0.1 วินาที | 143 |

ใช้เมื่อแก้โปรแกรมเองไม่ได้ หรือโปรแกรมเปิด process ลูกบ่อย เช่น headless browser ใน Compose เขียน `init: true` แต่ `--init` แค่ส่งสัญญาณต่อ ถ้าอยากให้แอป **เก็บงานก่อนปิด** ต้องเขียนรับเองอยู่ดี

## 9. รวมทั้งหมด: `docker run -d -p 8080:80 nginx`

1. CLI ส่ง request ไปที่ dockerd ผ่าน `/var/run/docker.sock`
2. ไม่มี image จึงให้ containerd ดึง index → manifest ของ CPU เรา → layer ที่ยังไม่มี
3. ซ้อน layer ด้วย OverlayFS วางชั้นเขียนได้ไว้บน
4. สร้าง network namespace เสียบสายเข้า bridge แจก IP
5. ตั้งกฎ NAT ให้ port 8080 วิ่งเข้า container
6. runc สร้าง namespace ที่เหลือ เขียนค่า cgroup ถอด capability แล้วเปิด nginx
7. runc จบ shim เฝ้าต่อและเก็บ log

เวลามีอะไรพัง ถามว่าพังที่ข้อไหน จะรู้ว่าต้องไปดูตรงไหน

## แบบฝึก

1. เปิด container หนึ่งตัว หา PID บนเครื่องแม่ แล้ว `sudo kill` จากข้างนอก `docker ps -a` แสดงอะไร
2. เทียบ `/proc/<pid>/ns` ของ container สองตัวที่ใช้ `--network container:` ร่วมกัน ตัวไหนเลขตรงกัน
3. `docker run -d --name cpu --cpus 0.2 alpine sh -c 'while :; do :; done'` แล้วดู `docker stats` ควรได้ราว 20%
4. สร้าง container เองด้วย `unshare` แล้วลองทำให้ network แยกด้วย (ตัวเลือก `--net`) ข้างในเห็นการ์ด network อะไรบ้าง
5. **ทำให้พัง:** ทำให้เกิด zombie ใน container แล้วแก้ด้วย `--init`

## เช็กความเข้าใจ

1. ทำไม container เปิดเร็วกว่า VM
2. หลักฐานข้อไหนบอกว่า root ใน container คือ root ของเครื่องแม่
3. แอปใน container ที่จำกัด 512 MB เปิด worker 64 ตัวแล้วถูกปิด เกิดจากอะไร
4. Kubernetes เลิกใช้ Docker แล้ว image ที่เรา build ใช้ต่อได้ไหม เพราะอะไร
5. `--init` แก้อะไรได้ และแก้อะไรไม่ได้

<details><summary>เฉลย</summary>

1. ไม่มี kernel ให้ boot เป็นการเปิด process ที่ตั้ง namespace กับ cgroup
2. namespace `user` มีเลขเดียวกัน และ `ps` บนเครื่องแม่แสดงเจ้าของเป็น root
3. แอปเห็นจำนวน CPU และ memory ของทั้งเครื่อง ไม่เห็นเพดานของตัวเอง จึงเปิดมากเกินไป
4. ได้ image เป็นมาตรฐาน OCI และ containerd ใช้ตรง ๆ ได้
5. ส่งต่อสัญญาณและเก็บ zombie ได้ แต่ไม่ได้ทำให้แอปเก็บงานค้างก่อนปิด
</details>

## อ่านต่อ

[Docker overview](https://docs.docker.com/get-started/docker-overview/) · [Docker security](https://docs.docker.com/engine/security/) · [OverlayFS driver](https://docs.docker.com/engine/storage/drivers/overlayfs-driver/) · `man 7 namespaces` และ `man 7 cgroups`

[← 4.7](7-registry-security.md) · [ถัดไป: 4.9 แก้ปัญหา →](9-debug.md)
