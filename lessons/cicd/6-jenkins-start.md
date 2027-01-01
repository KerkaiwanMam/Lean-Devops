# 5.6 Jenkins: เปิดใช้และรัน pipeline แรก

**จบตอนนี้ทำได้:** เปิด Jenkins ด้วย Docker อธิบายได้ว่าแต่ละส่วนทำอะไร และรัน pipeline ของ `demo` ผ่าน

## Jenkins ต่างจาก GitHub Actions อย่างไร

GitHub Actions เป็นบริการ เราเขียนแค่ไฟล์ ส่วน Jenkins เป็น **โปรแกรมที่เราต้องติดตั้งและดูแลเอง**

| | GitHub Actions | Jenkins |
|---|---|---|
| ใครดูแล server | GitHub | เรา |
| เพิ่มความสามารถด้วย | action | plugin |
| เครื่องที่รันงาน | ใหม่ทุกครั้ง | มักเป็นเครื่องเดิม ไฟล์เก่าค้างได้ |
| อยู่ใน network ปิดได้ | ต้องตั้ง self-hosted runner | ได้ตามธรรมชาติ |
| ค่าใช้จ่าย | ตามเวลาที่ใช้ | ค่าเครื่องและเวลาคนดูแล |

ควรเรียนเพราะองค์กรที่มีระบบเดิมยังใช้อยู่ โปรเจกต์ใหม่บน GitHub ใช้ Actions ง่ายกว่า

## ส่วนประกอบ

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

**ไม่รันงานบน controller** งานที่รันบนนั้นอ่านไฟล์ของ Jenkins ได้ทั้งหมดรวมถึงความลับ Jenkins แนะนำให้ตั้ง executor ของ controller เป็น 0 ([Controller isolation](https://www.jenkins.io/doc/book/security/controller-isolation/)) lab นี้ตั้งไว้ให้แล้ว

## เปิด Jenkins

ไฟล์ทั้งหมดอยู่ใน [`labs/jenkins`](../../labs/jenkins) ต้องมี Docker, memory ว่างราว 4 GB และคำสั่ง `ssh-keygen`

```bash
cd labs/jenkins
./setup.sh
docker compose up --build --detach --wait
cat secrets/admin_password
```

เปิด <http://localhost:8081> เข้าด้วยชื่อ `admin` กด job **demo** แล้ว **Build Now** หรือสั่งจาก terminal

```bash
./run-job.sh demo
```

[pipeline บน GitHub](../../.github/workflows/jenkins-lab.yml) เปิด Jenkins ชุดเดียวกันนี้และรัน job ให้ผ่านทุกครั้งที่ไฟล์เปลี่ยน

ถ้า fork ไปแก้เอง ต้อง push ก่อน เพราะ Jenkins ดึงโค้ดจาก GitHub ไม่ได้อ่านไฟล์ในเครื่อง `setup.sh` ใช้ที่อยู่ของ `origin` และ branch ปัจจุบัน

## มีอะไรใน lab

| Service | ทำอะไร |
|---|---|
| `jenkins` | controller พร้อม plugin ที่ระบุใน [`plugins.txt`](../../labs/jenkins/plugins.txt) |
| `agent` | รับคำสั่งผ่าน SSH มี Python และ Docker CLI |
| `docker` | Docker อีกตัวสำหรับ pipeline โดยเฉพาะ |

**ทำไมต้องมี Docker อีกตัว** วิธีที่เห็นบ่อยคือ mount `/var/run/docker.sock` เข้าไป แต่ใครแก้ `Jenkinsfile` ได้ก็จะคุมเครื่องแม่ได้ทั้งเครื่อง การแยกเป็น **dind** จำกัดความเสียหายได้ดีกว่า แต่ยังต้องใช้โหมด privileged จึง **ไม่ใช่กำแพงที่สมบูรณ์** ระบบจริงใช้ agent เป็นเครื่องแยกที่ทิ้งได้

ผลที่ตามมา: port ที่ pipeline เปิดจะอยู่ในเครื่องของ dind ไม่ใช่ของ agent และ `-v "$PWD":/app` จะมองไม่เห็นไฟล์ของ agent สองข้อนี้ทำให้คนงงมากที่สุด

## ตั้งค่าเป็นโค้ด

ปกติต้องคลิกตั้งค่าในหน้าเว็บ พอเครื่องหายก็จำไม่ได้ **Configuration as Code (JCasC)** ย้ายทุกอย่างมาไว้ในไฟล์ ดู [`jenkins.yaml`](../../labs/jenkins/jenkins.yaml)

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
- ลบ Jenkins ทิ้งแล้วเปิดใหม่จะได้ตัวเดิม ทั้งผู้ใช้, agent และ job
- แก้ในหน้าเว็บได้ แต่จะถูกทับเมื่อโหลดไฟล์ใหม่ ให้แก้ที่ไฟล์เสมอ

อ่านต่อ: [Jenkins: Configuration as Code](https://www.jenkins.io/doc/book/managing/casc/)

## Lab

1. เปิด Jenkins รัน `demo` แล้วหาใน log ว่ารันบน agent ตัวไหน
2. ไล่ดู [`Jenkinsfile`](../../labs/demo/Jenkinsfile) จับคู่แต่ละ stage กับ log
3. `docker compose down --volumes` แล้วเปิดใหม่ มีอะไรกลับมาเอง และอะไรหายไป
4. **ทำให้พัง:** `docker compose stop agent` แล้วรัน job ดูว่า Jenkins บอกอะไร
5. **ทำให้พัง:** เปลี่ยน label ใน `Jenkinsfile` เป็นชื่อที่ไม่มี แล้วเทียบอาการกับข้อ 4

## เช็กความเข้าใจ

1. ทำไมตั้ง executor ของ controller เป็น 0
2. mount `docker.sock` ให้ agent มีความเสี่ยงอะไร
3. build ค้างอยู่ในคิวไม่เริ่มสักที ควรดูอะไร

<details><summary>เฉลย</summary>

1. งานบน controller อ่านไฟล์และความลับของ Jenkins ได้
2. คนที่แก้ pipeline ได้จะสั่ง Docker ของเครื่องแม่ได้ ซึ่งเท่ากับมีสิทธิ์ root
3. agent ต่ออยู่ไหม มี label ตรงไหม และ executor ว่างไหม

Lab ข้อ 3: การตั้งค่าและ job กลับมา แต่ประวัติ build หายไป เพราะอยู่ใน `JENKINS_HOME`
</details>

[← 5.5](5-debug-security.md) · [ถัดไป: 5.7 Jenkinsfile →](7-jenkinsfile.md)
