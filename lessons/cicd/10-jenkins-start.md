# 5.10 Jenkins: เปิดใช้และรัน pipeline แรก

**จบตอนนี้ทำได้:** เปิด Jenkins ด้วย Docker อธิบายได้ว่าแต่ละส่วนทำอะไร รัน pipeline ของ `demo` ผ่าน และบอกได้ว่างานค้างในคิวเพราะอะไร

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** 5.1–5.3, [4.5 Compose](../docker/5-compose.md)

## 1. Jenkins ต่างจาก GitHub Actions ตรงไหน

GitHub Actions เป็นบริการ เราเขียนแค่ไฟล์ ส่วน Jenkins เป็น **โปรแกรมที่เราต้องติดตั้งและดูแลเอง** เหมือนเช่าแท็กซี่กับซื้อรถ

| | GitHub Actions | Jenkins |
|---|---|---|
| ใครดูแล server | GitHub | เรา |
| เพิ่มความสามารถด้วย | action | plugin |
| เครื่องที่รันงาน | ใหม่ทุกครั้ง | มักเป็นเครื่องเดิม ไฟล์เก่าค้างได้ |
| อยู่ใน network ปิดได้ | ต้องตั้ง self-hosted runner | ได้ตามธรรมชาติ |
| ค่าใช้จ่าย | ตามเวลาที่ใช้ | ค่าเครื่องและเวลาคนดูแล |

ควรเรียนเพราะองค์กรที่มีระบบเดิมยังใช้อยู่ คนที่ดูแล Jenkins ได้ **และ** ย้ายออกเป็น มีค่ากว่าคนที่รู้แค่อย่างเดียว ส่วนโปรเจกต์ใหม่บน GitHub ใช้ Actions ง่ายกว่า

## 2. ส่วนประกอบ

```mermaid
flowchart LR
  A[คน หรือ webhook] --> B[Controller<br/>หน้าเว็บ คิวงาน ตั้งค่า]
  B -- SSH --> C[Agent<br/>รันคำสั่งจริง]
  C -- TLS --> D[Docker สำหรับ build]
  B --> E[(JENKINS_HOME)]
```

| คำ | ความหมาย |
|---|---|
| **Controller** | ตัวหลัก เก็บการตั้งค่า จัดคิว แสดงผล |
| **Agent** | เครื่องที่รันงาน เทียบได้กับ runner |
| **Executor** | ช่องทำงานบน agent มี 2 ช่องก็ทำได้ 2 งานพร้อมกัน |
| **Label** | ป้ายของ agent ให้ pipeline เลือกเครื่อง |
| **Plugin** | ส่วนเสริม แม้แต่ Git ก็เป็น plugin |
| **Job** | งานหนึ่งชนิด รันแต่ละครั้งเรียกว่า **build** |
| **Workspace** | โฟลเดอร์ทำงานของ job บน agent |
| **JENKINS_HOME** | โฟลเดอร์ที่เก็บทุกอย่างของ controller |

**ไม่รันงานบน controller** งานที่รันบนนั้นอ่านไฟล์ของ Jenkins ได้ทั้งหมดรวมถึงความลับ จึงตั้ง executor ของ controller เป็น 0 ([Controller isolation](https://www.jenkins.io/doc/book/security/controller-isolation/)) lab นี้ตั้งไว้ให้แล้ว

## 3. เปิด Jenkins

ไฟล์ทั้งหมดอยู่ใน [`labs/jenkins`](../../labs/jenkins) ต้องมี Docker, memory ว่างราว 4 GB และคำสั่ง `ssh-keygen`

```bash
cd labs/jenkins
./setup.sh
docker compose up --build --detach --wait
```

ครั้งแรกใช้เวลาโหลด plugin บนเครื่องของ GitHub ใช้ราว 41 วินาที เครื่องบ้านอาจหลายนาที จากนั้นเปิด <http://localhost:8081> เข้าด้วยชื่อ `admin` รหัสอยู่ใน `secrets/admin_password` กด job **demo** แล้ว **Build Now** หรือสั่งจาก terminal

```bash
./run-job.sh demo
```

[pipeline บน GitHub](../../.github/workflows/jenkins-lab.yml) เปิด Jenkins ชุดเดียวกันนี้และรันทุก job ทุกครั้งที่ไฟล์เปลี่ยน

> **Jenkins ไม่ได้อ่านไฟล์ในเครื่องคุณ** มันดึงโค้ดจาก GitHub ตาม `origin` และ branch ปัจจุบัน แก้ `Jenkinsfile` แล้วต้อง push ก่อนถึงจะเห็นผล

## 4. อ่าน log แรก

```console
Started by user admin
Cloning repository https://github.com/KerkaiwanMam/Lean-Devops
Running on docker-agent in /home/jenkins/agent/workspace/demo
[Pipeline] stage
[Pipeline] sh
+ .venv/bin/ruff check .
All checks passed!
+ .venv/bin/pytest -q --junitxml=report.xml
9 passed, 1 skipped in 0.27s
[Pipeline] junit
Recording test results
...
Finished: SUCCESS
```

| บรรทัด | บอกอะไร |
|---|---|
| `Started by` | ใครหรืออะไรทำให้เริ่ม |
| `Running on docker-agent in ...` | agent ตัวไหน และ workspace อยู่ที่ไหน |
| `[Pipeline] sh` | กำลังเรียกขั้นของ Jenkins |
| `+ ...` | คำสั่ง shell ที่รันจริง |
| `Finished:` | ผลสรุป: `SUCCESS`, `UNSTABLE`, `FAILURE`, `ABORTED` |

`UNSTABLE` เป็นสถานะที่ GitHub ไม่มี แปลว่ารันจบแต่มี test ไม่ผ่าน เป็นสีเหลือง หลายทีมตั้งให้ผ่านไปขั้นถัดไปได้โดยไม่รู้ตัว

## 5. งานค้างในคิว

อาการที่เจอบ่อย กดรันแล้วไม่มีอะไรเกิดขึ้น เราทดลองสองแบบพร้อมกัน: หยุด agent ตัวเดียวที่มี และสั่งงานที่ขอป้าย `gpu` ซึ่งไม่มีอยู่จริง แล้วถามคิวว่ารออะไร

```console
‘docker-agent’ is offline
There are no nodes with the label ‘gpu’
```

เปิด agent กลับมา งานแรกเริ่มเองโดยไม่ต้องกดใหม่

```console
Still waiting to schedule task
‘docker-agent’ is offline
Running on docker-agent in /home/jenkins/agent/workspace/waits
ได้ agent แล้ว
Finished: SUCCESS
```

ส่วนงานที่ขอ `gpu` **ยังรออยู่ และจะรอตลอดไป** ไม่มี error ไม่มีการแจ้งเตือน นี่คือเหตุผลที่ทุก pipeline ต้องมี `timeout`

ในหน้าเว็บ เอาเมาส์ชี้ที่งานในคิวจะเห็นข้อความเดียวกัน ทดลองเองด้วย `./experiment.sh queue`

| ข้อความ | แก้ที่ |
|---|---|
| `is offline` | agent ดับหรือต่อไม่ได้ ดู log ของ node |
| `no nodes with the label` | สะกดป้ายผิด หรือไม่มีเครื่องแบบนั้น |
| `Waiting for next available executor` | เครื่องเต็ม เพิ่ม executor หรือ agent |

## 6. มีอะไรใน lab

| Service | ทำอะไร |
|---|---|
| `jenkins` | controller พร้อม plugin ที่ระบุใน [`plugins.txt`](../../labs/jenkins/plugins.txt) |
| `agent` | รับคำสั่งผ่าน SSH มี Python และ Docker CLI |
| `docker` | Docker อีกตัวสำหรับ pipeline โดยเฉพาะ |

**ทำไมต้องมี Docker อีกตัว** วิธีที่เห็นบ่อยคือ mount `/var/run/docker.sock` เข้าไป แต่ใครแก้ `Jenkinsfile` ได้ก็จะคุมเครื่องแม่ได้ทั้งเครื่อง ([ตอน 4.7](../docker/7-registry-security.md)) การแยกเป็น **dind** จำกัดความเสียหายได้ดีกว่า แต่ยังต้องใช้โหมด privileged จึง **ไม่ใช่กำแพงที่สมบูรณ์** ระบบจริงใช้ agent เป็นเครื่องแยกที่ทิ้งได้

ผลที่ตามมาสองข้อที่ทำให้คนงงที่สุด

- port ที่ pipeline เปิดอยู่ใน **เครื่องของ dind** ไม่ใช่ของ agent `curl localhost:8080` จาก agent จึงไม่เจอ ใน `Jenkinsfile` ของเราจึงส่ง smoke test เข้าไปรันฝั่งนั้น
- `-v "$PWD":/app` มองไม่เห็นไฟล์ของ agent เพราะ path ถูกแปลฝั่ง Docker daemon จะได้โฟลเดอร์ว่าง

## 7. ตั้งค่าเป็นโค้ด

ปกติต้องคลิกตั้งค่าในหน้าเว็บหลายสิบหน้า พอเครื่องหายก็ไม่มีใครจำได้ **Configuration as Code (JCasC)** ย้ายทุกอย่างมาไว้ในไฟล์ ดู [`jenkins.yaml`](../../labs/jenkins/jenkins.yaml)

```yaml
jenkins:
  numExecutors: 0 # ไม่รันงานบน controller
  securityRealm:
    local:
      allowsSignup: false
      users:
        - id: admin
          password: "${readFile:/run/secrets/admin_password}"
```

- ไฟล์นี้ commit ได้ เพราะความลับถูกอ่านจาก Docker secret ตอนเปิด
- ลบ Jenkins ทิ้งแล้วเปิดใหม่จะได้ตัวเดิม ทั้งผู้ใช้, agent, credential และ job
- แก้ในหน้าเว็บได้ แต่จะถูกทับเมื่อโหลดไฟล์ใหม่ ให้แก้ที่ไฟล์เสมอ
- รับช่วง Jenkins เก่ามา ให้ติดตั้ง plugin แล้วใช้ **View Configuration** ส่งออกค่าปัจจุบันเป็นจุดเริ่ม ต้องตรวจเองก่อนใช้

## แบบฝึก

1. เปิด Jenkins รัน `demo` แล้วหาใน log ว่ารันบน agent ตัวไหน
2. ไล่ดู [`Jenkinsfile`](../../labs/demo/Jenkinsfile) จับคู่แต่ละ stage กับ log
3. `docker compose down --volumes` แล้วเปิดใหม่ มีอะไรกลับมาเอง และอะไรหายไป
4. **ทำให้พัง:** `docker compose stop agent` แล้วรัน job หาข้อความที่บอกสาเหตุในหน้าเว็บ แล้วเปิดกลับ
5. **ทำให้พัง:** เปลี่ยนพอร์ตของ agent ใน `jenkins.yaml` เป็น 2222 เปิดใหม่ด้วย `docker compose up --build -d` แล้วหา log ของ node
6. **โจทย์ซ่อม:** pipeline สั่ง `docker run -v "$PWD/site":/usr/share/nginx/html nginx` แล้วได้หน้า 403 ทั้งที่ไฟล์มีอยู่ใน workspace

<details><summary>แนวตอบข้อ 3 และ 6</summary>

ข้อ 3: การตั้งค่าและ job กลับมา แต่ประวัติ build หายไป เพราะอยู่ใน `JENKINS_HOME`

ข้อ 6: path ถูกแปลฝั่ง dind ซึ่งไม่มีไฟล์ จึงได้โฟลเดอร์ว่าง ใช้ `COPY` ลงใน image หรือ `docker cp` แทน
</details>

## เช็กความเข้าใจ

1. ทำไมตั้ง executor ของ controller เป็น 0
2. mount `docker.sock` ให้ agent มีความเสี่ยงอะไร
3. งานขอ label ที่ไม่มีอยู่จริง จะเกิดอะไรขึ้น
4. แก้ `Jenkinsfile` ในเครื่องแล้วกดรัน ทำไมไม่เปลี่ยน

<details><summary>เฉลย</summary>

1. งานบน controller อ่านไฟล์และความลับของ Jenkins ได้
2. คนที่แก้ pipeline ได้จะสั่ง Docker ของเครื่องแม่ได้ ซึ่งเท่ากับมีสิทธิ์ root
3. รออยู่ในคิวตลอดไปโดยไม่ error เว้นแต่ตั้ง `timeout`
4. Jenkins ดึงจาก GitHub ต้อง push ก่อน
</details>

## อ่านต่อ

- [Jenkins: Managing nodes](https://www.jenkins.io/doc/book/managing/nodes/)
- [Jenkins: Configuration as Code](https://www.jenkins.io/doc/book/managing/casc/)

[← 5.9](9-gitlab.md) · [ถัดไป: 5.11 Jenkinsfile →](11-jenkinsfile.md)
