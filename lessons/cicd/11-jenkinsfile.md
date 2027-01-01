# 5.11 Jenkinsfile ทีละส่วน

**จบตอนนี้ทำได้:** เขียน `Jenkinsfile` เองได้ ใช้ความลับอย่างปลอดภัย รู้กับดักของ workspace ที่ไม่ถูกล้าง ใช้ shared library และให้ pipeline เริ่มเองเมื่อ push

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [5.10](10-jenkins-start.md)

**Jenkinsfile** คือไฟล์ pipeline ที่อยู่ใน repo คู่กับโค้ด เขียนได้สองแบบ

- **Declarative** ขึ้นต้นด้วย `pipeline { }` มีโครงชัดเจน ตรวจไวยากรณ์ได้ **ใช้แบบนี้**
- **Scripted** ขึ้นต้นด้วย `node { }` เป็นภาษา Groovy เต็มรูป ยืดหยุ่นแต่ดูแลยาก พบในระบบเก่า

ผลลัพธ์ในตอนนี้มาจากสองไฟล์ที่รันจริง: [`labs/demo/Jenkinsfile`](../../labs/demo/Jenkinsfile) และ [`labs/jenkins/features/Jenkinsfile`](../../labs/jenkins/features/Jenkinsfile) รันเองได้ด้วย `./run-job.sh demo` และ `./run-job.sh features Release`

## 1. ส่วนหัว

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

## 2. Stage และทำพร้อมกัน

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

- `parallel` รันสอง stage พร้อมกัน `failFast` ให้ตัวหนึ่งพังแล้วหยุดอีกตัวทันที
- `junit` อ่านผล test มาแสดงเป็นหน้าและกราฟย้อนหลัง ใส่ใน `always` เพื่อให้เห็นผลแม้ test ไม่ผ่าน

## 3. Workspace: เรื่องที่คนมาจาก GitHub พลาด

### `sh` แต่ละครั้งเริ่มใหม่

```groovy
        sh 'pwd; mkdir -p tmp; cd tmp; pwd'
        sh 'pwd'
        dir('tmp') { sh 'pwd' }
```

```console
/home/jenkins/agent/workspace/features
/home/jenkins/agent/workspace/features/tmp
/home/jenkins/agent/workspace/features
/home/jenkins/agent/workspace/features/tmp
```

`cd` หายไปใน `sh` ถัดไป ใช้ `dir` แทน

### ไฟล์ไม่ถูกลบ

สั่งให้เติมหนึ่งบรรทัดลงไฟล์ทุกครั้งที่รัน แล้วรันสอง build

```console
# build ที่ 1
leftover lines: 1
# build ที่ 2
leftover lines: 2
```

**build ที่สองเห็นของ build แรก** บน GitHub จะได้ 1 เสมอเพราะเครื่องใหม่ทุกครั้ง ของที่ค้างมักเป็นต้นเหตุของ "ผ่านบน Jenkins แต่ไม่ผ่านบนเครื่องคนอื่น" เช่น ไฟล์ที่ถูกลบจาก repo แล้วแต่ยังอยู่ใน workspace

ทางแก้ จากเบาไปหนัก: ลบของที่สร้างใน `post { cleanup }` → `deleteDir()` ตอนเริ่ม → ใช้ agent แบบเปิดใหม่ทุก build

## 4. ค่าและผลของคำสั่ง

```groovy
        script {
          env.VERSION = sh(script: 'echo "1.0.$BUILD_NUMBER"', returnStdout: true).trim()
          def code = sh(script: 'exit 3', returnStatus: true)
          echo "version=${env.VERSION} exit code=${code}"
        }
```

```console
version=1.0.1 exit code=3
```

- `returnStdout` เอาข้อความที่พิมพ์มาเป็นค่า **ต้องมี `.trim()`** ไม่อย่างนั้นมีขึ้นบรรทัดใหม่ติดมา
- `returnStatus` เอา exit code มา และ **ไม่ทำให้พัง** ต้องตรวจเอง
- `script { }` คือช่องสำหรับเขียน Groovy ใน Declarative ถ้าเกินห้าบรรทัด ให้ย้ายไปเป็น shell script

### Parameter

```groovy
  parameters {
    string(name: 'WHO', defaultValue: 'team', description: 'ทักทายใคร')
  }
```

ใช้เป็น `$WHO` ใน `sh` หรือ `params.WHO` ใน Groovy ผลของสอง build แรก

```console
# build ที่ 1
hello , version 1.0.1
# build ที่ 2
hello team, version 1.0.2
```

**build แรกได้ค่าว่าง ทั้งที่ตั้งค่าเริ่มต้นไว้** เพราะ Jenkins รู้จัก parameter หลังอ่านไฟล์ครั้งแรกเท่านั้น ตอนกดรันครั้งแรกมันยังไม่รู้ว่ามี ทุก job ใหม่ที่มี parameter จึงต้องรันทิ้งหนึ่งครั้ง และต้องเขียนให้ค่าว่างไม่ทำเรื่องอันตราย

ผลอีกอย่างคือที่อยู่ API เปลี่ยน พอ job มี parameter แล้ว `/build` ตอบ 400 ต้องเรียก `/buildWithParameters` เราเจอเองตอนทำ lab นี้

## 5. ความลับ

เก็บใน **Manage Jenkins → Credentials** แล้วเรียกด้วยรหัส

```groovy
        withCredentials([usernamePassword(credentialsId: 'fake-registry',
                                          usernameVariable: 'REG_USER',
                                          passwordVariable: 'REG_PASS')]) {
          sh 'echo "single quote: $REG_USER $REG_PASS"'
          sh "echo 'double quote: ${REG_PASS}'"
        }
```

```console
Masking supported pattern matches of $REG_PASS
single quote: robot ****
Warning: A secret was passed to "sh" using Groovy String interpolation, which is insecure.
		 Affected argument(s) used the following variable(s): [REG_PASS]
double quote: ****
```

log ดูเหมือนกัน แต่ข้างในต่างกันมาก

| | single quote | double quote |
|---|---|---|
| ใครแทนค่า | shell | Groovy ก่อนส่งให้ shell |
| สิ่งที่อยู่ในรายการ process | `$REG_PASS` | **รหัสจริง** |
| รหัสมี `'; rm -rf` | ปลอดภัย | **กลายเป็นคำสั่ง** |

เป็นช่องโหว่ชนิดเดียวกับ `${{ }}` ใน `run` (ตอน 5.7) กฎเดียวกัน: **`sh` ใช้ single quote เสมอ** ([เอกสาร](https://www.jenkins.io/doc/book/pipeline/jenkinsfile/#string-interpolation))

ใน lab ค่าแบบ base64 ก็ถูกปิดให้ด้วย แต่อย่าพึ่งพา ค่าที่ถูกแบ่งหรือแปลงแบบอื่นหลุดได้

## 6. ส่งไฟล์ข้าม agent

stage ที่ใช้คนละ agent มองไม่เห็นไฟล์กัน ใช้ `stash`

```groovy
        stash name: 'report', includes: 'report.txt'
        // อีก stage หนึ่ง
        unstash 'report'
```

```console
Stashed 1 file(s)
...
42 passed
```

| | `stash` | `archiveArtifacts` |
|---|---|---|
| อยู่นาน | ภายใน build เดียว | จนกว่า build จะถูกลบ |
| ใช้ | ส่งข้าม agent | ให้คนโหลด |

ไฟล์ใหญ่อย่าใช้ `stash` เพราะทุกอย่างวิ่งผ่าน controller

## 7. เงื่อนไขและการอนุมัติ

```groovy
    stage('Only on main') {
      when { branch 'main' }
      steps { echo 'ไม่ควรเห็นบรรทัดนี้' }
    }

    stage('Approve') {
      input {
        message 'ขึ้น production เลยไหม'
        id 'release'
      }
      steps { echo 'อนุมัติแล้ว' }
    }
```

```console
Stage "Only on main" skipped due to when conditional
ขึ้น production เลยไหม
Proceed or Abort
Approved by admin
อนุมัติแล้ว
```

- **`when { branch }` ใช้ได้กับ Multibranch Pipeline เท่านั้น** ใน job แบบธรรมดามันเป็นเท็จเสมอแม้อยู่บน `main` จริง ให้ใช้ `expression { env.GIT_BRANCH == 'origin/main' }` แทน
- ระหว่างรอ `input` ถ้าตั้ง agent ไว้ที่ระดับบนสุด **เครื่องจะถูกจองไว้เฉย ๆ** จนกว่าจะมีคนกด จึงใช้ `agent none` ที่ระดับบน แล้วระบุ agent ในแต่ละ stage แบบไฟล์ `features`
- คนกดถูกบันทึกชื่อไว้ จำกัดคนได้ด้วย `submitter`
- เวลาที่รอนับรวมใน `timeout` ของ pipeline

## 8. พังแล้วทำอย่างไร

### ลองใหม่

```groovy
        retry(3) {
          sh '...'
        }
```

```console
attempt 1
ERROR: script returned exit code 1
Retrying
attempt 2
ERROR: script returned exit code 1
Retrying
attempt 3
```

ใช้กับงานที่ล้มเพราะ network เท่านั้น อย่าครอบ test (ตอน 5.4)

### ไปต่อ

```groovy
        catchError(buildResult: 'SUCCESS', stageResult: 'UNSTABLE') {
          sh 'echo "ตรวจเสริมไม่ผ่าน"; exit 1'
        }
```

stage เป็นสีเหลือง แต่ build ยังผ่าน เทียบได้กับ `continue-on-error`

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

ลำดับจริงใน log คือ `always: SUCCESS` → `success` → `cleanup` ใช้ `fixed` และ `regression` กับการแจ้งเตือน เพราะการส่งข้อความทุก build ทำให้ไม่มีใครอ่านภายในสัปดาห์เดียว

## 9. ใช้โค้ดร่วมกันหลาย repo

หลาย repo copy pipeline เดียวกัน ให้ย้ายไป **shared library** ใน lab อยู่ที่ [`labs/jenkins/library`](../../labs/jenkins/library/vars/buildInfo.groovy)

```groovy
// vars/buildInfo.groovy  ชื่อไฟล์คือชื่อขั้นที่เรียก
def call(String name) {
  withEnv(["APP_NAME=${name}"]) {
    sh 'echo "$APP_NAME build $BUILD_NUMBER commit $(git rev-parse --short HEAD)"'
  }
}
```

```groovy
// Jenkinsfile
@Library('lab') _
// ...
      steps { buildInfo 'demo' }
```

```console
Loading library lab@claude/serene-carson-so3wpp:labs/jenkins/library/
demo build 1 commit a83d365
```

- บรรทัด `Loading library` บอกว่าใช้เวอร์ชันไหน ดูตรงนี้ก่อนเวลาพฤติกรรมเปลี่ยนเอง
- ระบบจริงระบุเวอร์ชัน `@Library('my-library@1.2.0') _` ไม่อย่างนั้นแก้ library ครั้งเดียวพังทุก repo พร้อมกัน
- ค่าจากภายนอกส่งผ่าน `withEnv` แล้วใช้ single quote เหตุผลเดียวกับหัวข้อ 5
- library ที่ตั้งเป็น **trusted** ทำอะไรใน Jenkins ก็ได้ คนที่แก้ repo นั้นได้จึงเท่ากับเป็นผู้ดูแล Jenkins ([Shared libraries](https://www.jenkins.io/doc/book/pipeline/shared-libraries/))

## 10. ให้เริ่มเองเมื่อ push

| วิธี | ทำงานอย่างไร | ใช้เมื่อ |
|---|---|---|
| **Webhook** | GitHub เรียก Jenkins ทันทีที่ push | GitHub เข้าถึง Jenkins ได้ **ดีที่สุด** |
| **Poll SCM** | Jenkins ถาม GitHub เป็นระยะ | Jenkins อยู่ใน network ปิด |
| **Cron** | ตามเวลา | งานกลางคืน |

```groovy
triggers { pollSCM('H/5 * * * *') }
```

`H` ให้ Jenkins เลือกนาทีเอง job หลายร้อยตัวจะได้ไม่เริ่มพร้อมกัน trigger เริ่มมีผลหลังรันด้วยมือหนึ่งครั้ง เหตุผลเดียวกับ parameter

**Multibranch Pipeline** คือ job ที่สแกน repo แล้วสร้าง job ย่อยให้ทุก branch และ PR ที่มี `Jenkinsfile` งานทีมใช้แบบนี้ ต้องมี plugin **GitHub Branch Source** ซึ่ง lab นี้ยังไม่มี และต้องตั้งให้ดีว่าเชื่อ PR จาก fork แค่ไหน ถ้าเชื่อทุกคน คนนอกแก้ `Jenkinsfile` แล้วรันบนเครื่องเราได้

## 11. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

หัวข้อ 1–9 รันจริง ยกเว้น `deleteDir`, `submitter`, `fixed`, `regression`, `archiveArtifacts`, `expression` และการระบุเวอร์ชัน library ส่วนหัวข้อ 10 เขียนตามเอกสาร

## แบบฝึก

1. รัน `features` สองครั้ง เทียบ log หาความต่างสองจุด
2. เพิ่ม stage ที่แสดง `docker images` หลัง build ใน `demo`
3. ทำ test ให้ไม่ผ่าน push แล้วดูหน้า test ของ build นั้นว่าบอกอะไร
4. เขียน shared library ที่รับชื่อโฟลเดอร์แล้วรัน ruff กับ pytest ใช้กับ `demo`
5. **ทำให้พัง:** เปลี่ยน single quote เป็น double quote ในขั้นที่ใช้ความลับ อ่านคำเตือน แล้วหาว่าค่าโผล่ในรายการ process ไหม
6. **ทำให้พัง:** ตั้ง `timeout` 1 นาทีใน pipeline ที่มี `input` แล้วไม่กด
7. **โจทย์ซ่อม:** pipeline ผ่านบน Jenkins แต่ clone ใหม่แล้วรันเองขาดไฟล์ `config.json` ไม่มีใครรู้ว่าไฟล์มาจากไหน

<details><summary>แนวตอบข้อ 7</summary>

ไฟล์ค้างใน workspace จาก build เก่า หรือมีคนสร้างไว้ด้วยมือบน agent ใส่ `deleteDir()` แล้ว checkout ใหม่เพื่อพิสูจน์ จากนั้นเพิ่มขั้นที่สร้างไฟล์นั้นจริง ๆ
</details>

## เช็กความเข้าใจ

1. `sh 'cd app'` แล้วบรรทัดต่อไป `sh 'ls'` จะเห็นไฟล์ใน `app` ไหม
2. ทำไม `cleanup` สำคัญกว่าบน Jenkins เมื่อเทียบกับ GitHub Actions
3. job ใหม่มี parameter พร้อมค่าเริ่มต้น build แรกได้ค่าอะไร
4. ทำไมใช้ single quote กับความลับ ทั้งที่ log ปิดให้เหมือนกัน
5. Jenkins อยู่หลัง firewall จะให้เริ่มเองเมื่อ push อย่างไร

<details><summary>เฉลย</summary>

1. ไม่เห็น แต่ละ `sh` เริ่มใหม่ ใช้ `dir('app') { sh 'ls' }`
2. agent ใช้ซ้ำ ของค้างจึงกระทบ build ถัดไป
3. ค่าว่าง เพราะ Jenkins ยังไม่ได้อ่านไฟล์
4. double quote ทำให้ค่าจริงไปอยู่ในคำสั่ง เห็นได้ในรายการ process และตีความเป็นคำสั่งได้
5. ใช้ poll SCM เพราะเป็นฝ่ายออกไปถามเอง
</details>

## อ่านต่อ

- [Pipeline syntax](https://www.jenkins.io/doc/book/pipeline/syntax/)
- [Using a Jenkinsfile](https://www.jenkins.io/doc/book/pipeline/jenkinsfile/)

[← 5.10](10-jenkins-start.md) · [ถัดไป: 5.12 ดูแล Jenkins →](12-jenkins-operate.md)
