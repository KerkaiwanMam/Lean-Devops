# 5.7 Jenkinsfile ทีละส่วน

**จบตอนนี้ทำได้:** เขียน `Jenkinsfile` เองได้ ใช้ความลับอย่างปลอดภัย และให้ pipeline เริ่มเองเมื่อ push

**Jenkinsfile** คือไฟล์ pipeline ที่อยู่ใน repo คู่กับโค้ด เขียนได้สองแบบ

- **Declarative** ขึ้นต้นด้วย `pipeline { }` มีโครงชัดเจน **ใช้แบบนี้**
- **Scripted** ขึ้นต้นด้วย `node { }` เป็นภาษา Groovy เต็มรูป ยืดหยุ่นแต่ดูแลยาก พบในระบบเก่า

## ของจริง

จาก [`labs/demo/Jenkinsfile`](../../labs/demo/Jenkinsfile) ซึ่งทำงานเดียวกับ [GitHub Actions ของ demo](../../.github/workflows/demo-ci.yml)

```groovy
pipeline {
  agent { label 'docker' }

  options {
    timeout(time: 15, unit: 'MINUTES')
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '20'))
  }

  environment {
    TAG = "${env.GIT_COMMIT}"
  }
```

| ส่วน | ความหมาย | ใน GitHub Actions |
|---|---|---|
| `agent { label 'docker' }` | รันบน agent ที่มีป้าย `docker` | `runs-on` |
| `timeout` | ค้างเกิน 15 นาทีให้หยุด | `timeout-minutes` |
| `disableConcurrentBuilds` | ห้ามรันซ้อนกัน | `concurrency` |
| `buildDiscarder` | เก็บแค่ 20 build ล่าสุด **ไม่ตั้งแล้ว disk จะเต็ม** | retention |
| `environment` | ตัวแปรที่ใช้ได้ทุก stage | `env` |

Jenkins ดึงโค้ดให้เองตอนเริ่ม ไม่ต้องเขียนขั้น checkout

### ทำพร้อมกัน

```groovy
    stage('Check') {
      failFast true
      parallel {
        stage('Lint') {
          steps {
            dir('labs/demo') { sh '.venv/bin/ruff check .' }
          }
        }
        stage('Unit test') {
          steps {
            dir('labs/demo') { sh '.venv/bin/pytest -q --junitxml=report.xml' }
          }
          post {
            always { junit 'labs/demo/report.xml' }
          }
        }
      }
    }
```

- `parallel` รันสอง stage พร้อมกัน
- `failFast` ตัวหนึ่งพัง ให้หยุดอีกตัวทันที
- `dir` เปลี่ยนโฟลเดอร์ ใช้แทน `cd` เพราะ **`sh` แต่ละครั้งเริ่มใหม่ที่ workspace เสมอ**
- `junit` อ่านผล test มาแสดงเป็นกราฟ ใส่ใน `always` เพื่อให้เห็นผลแม้ test ไม่ผ่าน

### จบแล้วทำอะไร

```groovy
  post {
    failure {
      dir('labs/demo') { sh 'docker compose logs --tail 100 || true' }
    }
    cleanup {
      dir('labs/demo') { sh 'docker compose down --volumes || true' }
    }
  }
```

| เงื่อนไข | ทำเมื่อ |
|---|---|
| `always` | ทุกครั้ง |
| `success` / `failure` | ผ่าน / ไม่ผ่าน |
| `fixed` / `regression` | เพิ่งกลับมาผ่าน / เพิ่งเริ่มพัง เหมาะกับการแจ้งเตือน |
| `cleanup` | ท้ายสุดหลังเงื่อนไขอื่น |

**ต้องเก็บกวาดเสมอ** agent เป็นเครื่องเดิม ของที่ค้างจะไปกวน build ถัดไป ต่างจาก GitHub ที่ทิ้งเครื่องทุกครั้ง

## เงื่อนไขและการอนุมัติ

```groovy
stage('Deploy production') {
  when { branch 'main' }
  input { message 'ขึ้น production เลยไหม' }
  steps { sh './deploy.sh' }
}
```

- `when` รันเฉพาะเมื่อตรงเงื่อนไข
- `input` หยุดรอคนกด ระหว่างรอยังจอง agent ไว้ ให้ใช้ `agent none` ที่ระดับบนสุดแล้วระบุ agent ในแต่ละ stage

## ใช้ความลับ

เก็บใน **Manage Jenkins → Credentials** แล้วเรียกด้วยรหัส

```groovy
withCredentials([usernamePassword(credentialsId: 'registry',
                                  usernameVariable: 'REG_USER',
                                  passwordVariable: 'REG_PASS')]) {
  sh 'echo "$REG_PASS" | docker login ghcr.io -u "$REG_USER" --password-stdin'
}
```

> **ใช้ single quote เสมอ** `sh '... $REG_PASS'` ให้ shell แทนค่าเอง ถ้าใช้ double quote Groovy จะแทนค่าก่อน ความลับจึงไปโผล่ในรายการ process และอักขระพิเศษกลายเป็นคำสั่งได้ เป็นช่องโหว่แบบเดียวกับ script injection ในตอน 5.5 ([Jenkins: string interpolation](https://www.jenkins.io/doc/book/pipeline/jenkinsfile/))

Jenkins ซ่อนความลับใน log ให้ แต่ซ่อนเฉพาะที่ตรงตัวอักษร ถ้าถูกแปลงรูปก็หลุดได้

## ให้เริ่มเองเมื่อ push

| วิธี | ทำงานอย่างไร | ใช้เมื่อ |
|---|---|---|
| **Webhook** | GitHub เรียก Jenkins ทันทีที่ push | Jenkins เข้าถึงได้จาก GitHub **ดีที่สุด** |
| **Poll SCM** | Jenkins ถาม GitHub เป็นระยะ | Jenkins อยู่ใน network ปิด |
| **Cron** | ตามเวลา | งานกลางคืน |

```groovy
triggers { pollSCM('H/5 * * * *') }
```

`H` ให้ Jenkins เลือกนาทีเอง job หลายร้อยตัวจะได้ไม่เริ่มพร้อมกัน

**Multibranch Pipeline** คือ job ที่สแกน repo แล้วสร้าง job ย่อยให้ทุก branch และ PR ที่มี `Jenkinsfile` ใช้แบบนี้กับงานทีม ต้องติดตั้ง plugin **GitHub Branch Source** ซึ่ง lab นี้ยังไม่มี

ตั้งให้ดีว่าเชื่อ PR จาก fork แค่ไหน ถ้าเชื่อทุกคน คนนอกแก้ `Jenkinsfile` แล้วรันบนเครื่องเราได้ ([ตัวเลือก trust](https://www.jenkins.io/doc/pipeline/steps/params/multibranch/))

## ใช้โค้ดร่วมกันหลาย repo

เมื่อหลาย repo copy pipeline เดียวกัน ให้ย้ายไป **shared library** ซึ่งเป็นอีก repo หนึ่ง

```text
my-library/
└── vars/
    └── buildImage.groovy
```

```groovy
// vars/buildImage.groovy
def call(String name) {
  withEnv(["IMAGE_NAME=${name}"]) {
    sh 'docker build -t "$IMAGE_NAME:$GIT_COMMIT" .'
  }
}
```

```groovy
// Jenkinsfile
@Library('my-library@1.2.0') _
pipeline {
  agent { label 'docker' }
  stages {
    stage('Build') { steps { buildImage('demo') } }
  }
}
```

- ระบุเวอร์ชันหลัง `@` เสมอ มิฉะนั้นแก้ library ครั้งเดียวจะพังทุก repo พร้อมกัน
- library ที่ตั้งเป็น **trusted** ทำอะไรใน Jenkins ก็ได้ คนที่แก้ repo นั้นได้จึงเท่ากับเป็นผู้ดูแล Jenkins ([Shared libraries](https://www.jenkins.io/doc/book/pipeline/shared-libraries/))

ตัวอย่างในหัวข้อเงื่อนไข, ความลับ, trigger และ shared library เขียนตามเอกสาร **ยังไม่ได้รันจริง** ส่วนที่มาจาก `labs/demo/Jenkinsfile` รันผ่านแล้ว

## Lab

1. เพิ่ม stage ที่แสดง `docker images` หลัง build
2. ทำ test ให้ไม่ผ่าน push แล้วดูหน้า test ของ build นั้นว่าบอกอะไร
3. เพิ่ม `pollSCM` แล้ว push ดูว่าเริ่มเองไหม trigger จะเริ่มมีผลหลังรัน build ด้วยมือหนึ่งครั้ง
4. เพิ่ม credential ปลอมแล้วลองทั้ง single quote และ double quote อ่านคำเตือนใน log
5. เขียนตารางเทียบ pipeline เดียวกันบน Jenkins กับ GitHub Actions: เวลาที่ใช้ จำนวนบรรทัด และสิ่งที่ต้องดูแล

## เช็กความเข้าใจ

1. `sh 'cd app'` แล้วบรรทัดต่อไป `sh 'ls'` จะเห็นไฟล์ใน `app` ไหม
2. ทำไม `cleanup` สำคัญกว่าบน Jenkins เมื่อเทียบกับ GitHub Actions
3. Jenkins อยู่หลัง firewall ไม่มีใครเข้าจากข้างนอกได้ จะให้เริ่มเองเมื่อ push อย่างไร

<details><summary>เฉลย</summary>

1. ไม่เห็น แต่ละ `sh` เริ่มใหม่ ใช้ `dir('app') { sh 'ls' }`
2. agent ใช้ซ้ำ ของค้างจึงกระทบ build ถัดไป
3. ใช้ poll SCM เพราะเป็นฝ่ายออกไปถามเอง
</details>

[← 5.6](6-jenkins-start.md) · [ถัดไป: 5.8 ดูแล Jenkins →](8-jenkins-operate.md)
