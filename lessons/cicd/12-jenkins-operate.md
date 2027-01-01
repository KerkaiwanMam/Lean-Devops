# 5.12 ดูแล Jenkins และย้ายออก

**จบตอนนี้ทำได้:** อัปเดต สำรอง กู้คืน และแก้ปัญหา Jenkins ได้ และวางแผนย้ายไป GitHub Actions เป็น

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [5.11](11-jenkinsfile.md), [4.3 Volume](../docker/3-data.md)

## 1. ความปลอดภัยพื้นฐาน

Jenkins ถือสิทธิ์ขึ้น production และมี plugin จำนวนมากที่ต่างคนต่างเขียน จึงเป็นเป้าที่คุ้มค่า

- [ ] ไม่เปิดสู่อินเทอร์เน็ตโดยตรง ให้อยู่หลัง VPN หรือรับเฉพาะ webhook
- [ ] ไม่ให้คนที่ยังไม่ login เห็นอะไร
- [ ] executor ของ controller เป็น 0
- [ ] login ด้วยบัญชีกลางของบริษัท ไม่ใช่รหัสผ่านที่ใช้ร่วมกัน
- [ ] แยกสิทธิ์คนดู คนรัน และผู้ดูแล lab ของเราให้ทุกคนที่ login ทำได้ทุกอย่าง **ใช้กับทีมจริงไม่ได้**
- [ ] ติดตั้ง plugin เท่าที่ใช้ และติดตาม [Security Advisories](https://www.jenkins.io/security/advisories/)
- [ ] credential ให้สิทธิ์น้อยที่สุด และแยกตามโฟลเดอร์ของแต่ละทีม

จำไว้ว่า **คนที่แก้ `Jenkinsfile` ได้ ใช้ credential ทุกตัวที่ job นั้นเห็นได้** ไม่ต้องรู้รหัส แค่เขียนให้ส่งออกไป การแยกโฟลเดอร์จึงสำคัญกว่าการซ่อนค่า

## 2. อัปเดต

Jenkins มีสองสาย **LTS** นิ่งกว่าและเหมาะกับงานจริง ส่วน **weekly** ใหม่กว่า ตั้งแต่ LTS 2.555.1 ต้องใช้ Java 21 หรือ 25 ทั้ง controller และ agent ([Upgrade guide](https://www.jenkins.io/doc/upgrade-guide/2.555/))

ความยากอยู่ที่ plugin มันพึ่งพากันเป็นใยแมงมุม อัปเดตตัวหนึ่งอาจบังคับให้ตัวอื่นขยับ และบางตัวต้องการ Jenkins ใหม่กว่า การกดอัปเดตทั้งหมดในหน้าเว็บวันศุกร์จึงเสี่ยงมาก

lab นี้ตรึงทั้งเวอร์ชัน Jenkins และ plugin ไว้ในไฟล์ ขั้นตอนจึงกลายเป็นเรื่องปกติ

1. อ่าน [LTS changelog](https://www.jenkins.io/changelog-stable/) และ upgrade guide
2. แก้เลขใน `Dockerfile` และ `plugins.txt` บน branch ใหม่
3. ให้ CI เปิด Jenkins ชุดใหม่และรัน job จนผ่าน [`jenkins-lab`](../../.github/workflows/jenkins-lab.yml) ทำแบบนี้อยู่แล้ว ใช้ราว 1 นาทีครึ่งต่อชุด
4. สำรองของจริง แล้วจึงอัปเดต
5. พังก็กลับไป image เดิม พร้อมข้อมูลที่สำรองไว้ **ห้ามเอา Jenkins เก่ามาเปิดกับข้อมูลที่เวอร์ชันใหม่แก้ไปแล้ว**

## 3. สำรองและกู้คืน

ทุกอย่างอยู่ใน `JENKINS_HOME`

| สิ่งที่เก็บ | สำรองไหม |
|---|---|
| `config.xml`, `jobs/*/config.xml`, `credentials.xml` | ต้อง เว้นแต่ใช้ JCasC ครบแล้ว |
| `jobs/*/builds` | ถ้าต้องการประวัติ |
| `secrets/` และ `secret.key` | ต้อง แต่ **เก็บแยกจากชุดหลัก** |
| `plugins/` | ไม่ต้อง ถ้ามีรายชื่อพร้อมเวอร์ชัน |
| `workspace/`, cache | ไม่ต้อง สร้างใหม่ได้ |

`secrets/master.key` ใช้ถอดรหัส credential ทั้งหมด ขาดไปกู้ credential ไม่ได้ อยู่ชุดเดียวกับ backup คนที่ได้ไปก็ได้ความลับทั้งหมด Jenkins จึงแนะนำให้แยกเก็บ ([Backing up](https://www.jenkins.io/doc/book/system-administration/backing-up/))

```bash
mkdir -p backup
docker compose stop jenkins
docker run --rm -v jenkins_jenkins-home:/data:ro -v "$PWD/backup":/backup alpine \
  tar czf /backup/jenkins.tgz --exclude=./workspace --exclude=./secrets --exclude='./secret.key*' -C /data .
docker compose start jenkins
```

หยุดก่อนคัดลอก เพราะไฟล์ที่กำลังถูกเขียนอยู่จะได้ครึ่ง ๆ กลาง ๆ

### ซ้อมกู้

backup ที่ไม่เคยลองกู้คือความหวัง ไม่ใช่ backup เราทำครบวง: สำรอง → **ลบ volume ทิ้ง** → เปิดใหม่เปล่า ๆ → กู้ทับ แล้วถามประวัติ build ทุกช่วง

```console
ก่อน: [(1, 'SUCCESS')]
-rw-r--r-- 1 root root 186M Jan  1 15:31 jenkins.tgz
เปิดใหม่โดยไม่กู้: []
หลังกู้: [(1, 'SUCCESS')]
```

ทำเองด้วย `./experiment.sh backup` หลังรัน `demo` อย่างน้อยหนึ่งครั้ง อ่านผลให้ครบสามเรื่อง

1. **เปิดใหม่โดยไม่กู้ก็ใช้งานได้** ผู้ใช้, agent และ job กลับมาครบจาก JCasC ที่หายคือประวัติ
2. **186 MB สำหรับหนึ่ง build** ส่วนใหญ่คือ plugin ซึ่งอยู่ใน image อยู่แล้ว เพิ่ม `--exclude=./plugins` ให้เล็กลงได้
3. **กู้โดยไม่มีกุญแจแล้วยังใช้ได้** เพราะ credential ทั้งหมดมาจาก JCasC ถ้ามีตัวที่เพิ่มผ่านหน้าเว็บ ตัวนั้นจะอ่านไม่ออกจนกว่าจะเอา `secrets/` ที่แยกไว้กลับมาด้วย

## 4. แก้ปัญหา

| อาการ | สาเหตุที่พบบ่อย | ดูที่ |
|---|---|---|
| build ค้างในคิว | ไม่มี agent ที่ label ตรง, ดับ หรือเต็ม | ข้อความในคิว (ตอน 5.10) |
| agent offline | SSH key ผิด, Java ไม่ตรง, disk เต็ม | log ของ node นั้น |
| `docker: not found` | agent ไม่มี Docker CLI | image ของ agent |
| ผ่านบ้างไม่ผ่านบ้าง | ไฟล์เก่าค้างใน workspace | ตอน 5.11 |
| parameter ว่างในครั้งแรก | Jenkins ยังไม่ได้อ่านไฟล์ | รันอีกครั้ง |
| เรียก API ได้ 400 | job มี parameter | `/buildWithParameters` |
| เรียก API ได้ 403 `No valid crumb` | ขาด crumb ที่กัน CSRF | ขอ crumb ก่อน หรือใช้ API token |
| `Scripts not permitted to use method` | ถูก sandbox กัน | เลี่ยงก่อน อย่ากดอนุมัติโดยไม่เข้าใจ |
| หน้าเว็บช้า | build เก่ามากเกินไป หรือ memory ไม่พอ | `buildDiscarder`, memory ของ JVM |
| ตั้งรหัสผ่านใหม่แล้วเข้าไม่ได้ | ค่ามาจาก JCasC | แก้ที่ไฟล์แล้วเปิดใหม่ |
| disk เต็ม | build เก่า, image บน agent | `docker system df`, `buildDiscarder` |

```bash
docker compose logs --tail 100 jenkins
docker compose exec agent df -h
```

### เรื่องจริงจากการทำ lab นี้

script ที่สร้าง job ผ่าน API ได้ `500` สองรอบ รอบแรกเราเดาว่าเป็นเรื่องภาษาไทยใน XML แก้แล้ว push **ไม่หาย** พอไปอ่าน log ของ Jenkins จึงเจอ

```console
Caused by: org.xml.sax.SAXParseException; lineNumber: 1; columnNumber: 1; Premature end of file.
```

"จบไฟล์ก่อนเวลาที่บรรทัด 1 ช่องที่ 1" แปลว่า Jenkins ได้รับ **เนื้อหาว่างเปล่า** ไม่เกี่ยวกับภาษาเลย `curl` ของเราอ่านรหัสผ่านจาก stdin และสั่งให้อ่าน XML จาก stdin ด้วย ของมีชุดเดียวจึงหมดไปกับรหัสผ่าน

บทเรียน: เดาหนึ่งครั้งเสียไปหนึ่งรอบ อ่าน log ฝั่งที่ตอบ 500 ก่อนเสมอ ฝั่งที่เรียกรู้แค่ว่าพัง

## 5. ย้ายไป GitHub Actions

ไม่ต้องย้ายพร้อมกันทั้งหมด

1. **สำรวจ** มี job อะไร ใครใช้ รันครั้งล่าสุดเมื่อไร job ที่ไม่มีใครใช้ให้ลบ
2. **จัดกลุ่ม** ส่วนใหญ่มักซ้ำกันไม่กี่แบบ เลือกแบบที่มีมากที่สุดและเสี่ยงน้อยที่สุดก่อน
3. **ย้ายคำสั่งออกจาก Groovy** ไปไว้ใน script แล้วให้ทั้งสองระบบเรียกไฟล์เดียวกัน **ขั้นนี้สำคัญที่สุด** ใน repo นี้ `smoke-test.sh` ถูกเรียกจากทั้งสองฝั่งอยู่แล้ว
4. **รันคู่กัน** จนผลตรงกัน และลองทำให้พังทั้งสองฝั่ง
5. **ย้ายความลับ** โดยเปลี่ยนเป็น OIDC ถ้าทำได้ แล้วยกเลิกของเดิม
6. **ปิดของเก่า** หลังพ้นช่วงเฝ้าดู เปลี่ยนเป็นอ่านอย่างเดียวก่อนลบ

จุดที่แปลตรง ๆ ไม่ได้

| Jenkins | บน GitHub Actions |
|---|---|
| workspace ค้างข้าม build | ไม่มี ต้องใช้ cache หรือสร้างใหม่ |
| `input` | environment พร้อมผู้อนุมัติ |
| agent ใน network ภายใน | self-hosted runner หรือให้ปลายทางมาดึงเอง |
| plugin เฉพาะทาง | หา action หรือเขียนเป็น script |
| shared library | reusable workflow |
| กราฟผล test ย้อนหลัง | ไม่มีในตัว |

GitHub มีเครื่องมือช่วยแปลงชื่อ [GitHub Actions Importer](https://docs.github.com/en/actions/tutorials/migrate-to-github-actions/automated-migrations/jenkins-migration) ผลที่ได้เป็นร่าง ต้องตรวจเอง

### เทียบ pipeline เดียวกัน

| | GitHub Actions | Jenkins ใน lab |
|---|---|---|
| ไฟล์ pipeline | `demo-ci.yml` | `Jenkinsfile` |
| ไฟล์ที่ต้องดูแลเพิ่ม | ไม่มี | `Dockerfile` สองตัว, `compose.yaml`, `jenkins.yaml`, `plugins.txt` |
| เวลาต่อรอบ | 42 วินาที | ราว 48 วินาที เมื่อ Jenkins เปิดอยู่แล้ว |
| เปิดระบบ | ไม่ต้อง | ราว 41 วินาที |
| ใครแก้เมื่อระบบล่มตีสอง | GitHub | คุณ |

ความเร็วต่างกันเล็กน้อย **ต้นทุนจริงอยู่แถวที่สองและแถวสุดท้าย** ใช้ตารางแบบนี้เวลาเสนอให้ย้าย

## 6. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

การสำรอง, ลบ volume, กู้คืน และเวลาในตาราง รันจริงบน GitHub ส่วนการอัปเดตข้ามเวอร์ชัน, การกู้ credential ที่เพิ่มผ่านหน้าเว็บ และ Importer ยังไม่ได้ลอง

## แบบฝึก

1. สำรอง Jenkins ตามตัวอย่าง ลบ volume แล้วกู้จนเห็นประวัติ build เดิม
2. เพิ่ม credential หนึ่งตัวผ่านหน้าเว็บ ทำข้อ 1 อีกครั้งโดยไม่เก็บ `secrets/` ดูว่าเกิดอะไรกับ credential นั้น
3. เพิ่ม `--exclude=./plugins` วัดขนาด backup แล้วพิสูจน์ว่ากู้ได้
4. เปลี่ยนเวอร์ชัน plugin หนึ่งตัวใน `plugins.txt` แล้วทดสอบก่อนใช้จริงตามหัวข้อ 2
5. เขียนแผนย้าย job `demo` ไป GitHub Actions หนึ่งหน้า รวมวิธีย้อนกลับ
6. **ทำให้พัง:** เปลี่ยน `numExecutors` เป็น 1 เปิดใหม่ แล้วตั้ง pipeline เป็น `agent { label 'built-in' }` ให้แสดงรายชื่อไฟล์ใน `/var/jenkins_home/secrets` เพื่อเห็นความเสี่ยงด้วยตัวเอง ทำเฉพาะใน lab แล้วแก้กลับ
7. **โจทย์ซ่อม:** กู้ Jenkins สำเร็จ job ครบ แต่ทุก pipeline ที่ใช้ credential พังด้วยข้อความเรื่องถอดรหัส

<details><summary>แนวตอบข้อ 7</summary>

ไม่ได้เอา `secrets/` ชุดเดิมกลับมา Jenkins จึงสร้างกุญแจใหม่ที่ถอดของเก่าไม่ได้ เอากุญแจที่แยกเก็บไว้กลับมาแล้วเปิดใหม่ ถ้าไม่มี ต้องสร้าง credential ใหม่ทุกตัว
</details>

## เช็กความเข้าใจ

1. ทำไมต้องแยกเก็บ `master.key`
2. ใช้ JCasC แล้วยังต้องสำรองอะไร
3. ก่อนย้ายไป GitHub Actions ทำไมควรย้ายคำสั่งไปไว้ใน script ก่อน
4. API ตอบ 500 ควรดู log ฝั่งไหนก่อน

<details><summary>เฉลย</summary>

1. ใครมี backup พร้อมกุญแจจะถอดรหัส credential ได้ทั้งหมด
2. ประวัติ build และ credential ที่เพิ่มในหน้าเว็บพร้อมกุญแจของมัน
3. ทั้งสองระบบเรียก script เดียวกัน จึงเทียบผลได้ และเหลือแค่เปลี่ยนตัวเรียก
4. ฝั่งที่ตอบ 500 เพราะเป็นฝ่ายที่รู้ว่าพังตรงไหน
</details>

## อ่านต่อ

- [Jenkins: Backing up](https://www.jenkins.io/doc/book/system-administration/backing-up/)
- [Jenkins: Securing Jenkins](https://www.jenkins.io/doc/book/security/)

[← 5.11](11-jenkinsfile.md) · [สอบจบบท 5](../05-cicd.md#สอบจบบท) · [ถัดไป: บท 6 Cloud →](../06-cloud.md)
