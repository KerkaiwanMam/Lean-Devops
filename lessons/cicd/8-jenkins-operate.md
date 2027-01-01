# 5.8 ดูแล Jenkins และย้ายออก

**จบตอนนี้ทำได้:** อัปเดต สำรอง และแก้ปัญหา Jenkins ได้ และวางแผนย้ายไป GitHub Actions เป็น

## ความปลอดภัยพื้นฐาน

Jenkins ถือสิทธิ์ขึ้น production และมี plugin จำนวนมาก จึงเป็นเป้าที่คุ้มค่า

- [ ] ไม่เปิดสู่อินเทอร์เน็ตโดยตรง ให้อยู่หลัง VPN หรือรับเฉพาะ webhook
- [ ] ไม่ให้คนที่ยังไม่ login เห็นอะไร
- [ ] executor ของ controller เป็น 0
- [ ] login ด้วยบัญชีกลางของบริษัท ไม่ใช่รหัสผ่านที่ใช้ร่วมกัน
- [ ] แยกสิทธิ์คนดู คนรัน และผู้ดูแล lab ของเราให้ทุกคนที่ login ทำได้ทุกอย่าง **ใช้กับทีมจริงไม่ได้**
- [ ] ติดตั้ง plugin เท่าที่ใช้ และติดตาม [Security Advisories](https://www.jenkins.io/security/advisories/)
- [ ] credential ให้สิทธิ์น้อยที่สุด และแยกตามโฟลเดอร์ของแต่ละทีม

## อัปเดต

Jenkins มีสองสาย **LTS** นิ่งกว่าและเหมาะกับงานจริง ส่วน **weekly** ใหม่กว่า ตั้งแต่ LTS 2.555.1 ต้องใช้ Java 21 หรือ 25 ทั้ง controller และ agent ([Upgrade guide](https://www.jenkins.io/doc/upgrade-guide/2.555/))

lab นี้ตรึงทั้งเวอร์ชัน Jenkins และ plugin ไว้ในไฟล์ ขั้นตอนอัปเดตจึงเป็น

1. อ่าน [LTS changelog](https://www.jenkins.io/changelog-stable/) และ upgrade guide
2. แก้เลขใน `Dockerfile` และ `plugins.txt` บน branch ใหม่
3. ให้ CI เปิด Jenkins ชุดใหม่และรัน job จนผ่าน
4. สำรองของจริง แล้วจึงอัปเดต

ดู plugin ที่ติดตั้งอยู่พร้อมเวอร์ชันที่ **Manage Jenkins → Plugins → Installed plugins**

## สำรองข้อมูล

ทุกอย่างอยู่ใน `JENKINS_HOME`

| สิ่งที่เก็บ | สำรองไหม |
|---|---|
| `config.xml`, `jobs/*/config.xml`, `credentials.xml` | ต้อง เว้นแต่ใช้ JCasC ครบแล้ว |
| `jobs/*/builds` | ถ้าต้องการประวัติ |
| `secrets/` และ `secret.key` | ต้อง แต่ **เก็บแยกจากชุดหลัก** |
| `workspace/`, cache | ไม่ต้อง สร้างใหม่ได้ |

`secrets/master.key` ใช้ถอดรหัส credential ทั้งหมด ถ้าขาดไปจะกู้ credential ไม่ได้ ถ้าอยู่ชุดเดียวกับ backup คนที่ได้ backup ไปก็ได้ความลับทั้งหมด Jenkins จึงแนะนำให้แยกเก็บ ([Backing up](https://www.jenkins.io/doc/book/system-administration/backing-up/))

```bash
mkdir -p backup
docker compose stop jenkins
docker run --rm -v jenkins_jenkins-home:/data:ro -v "$PWD/backup":/backup alpine \
  tar czf /backup/jenkins.tgz --exclude=./workspace --exclude=./secrets --exclude='./secret.key*' -C /data .
docker compose start jenkins
```

คำสั่งนี้ไม่รวมกุญแจ ต้องสำรอง `secrets/` กับ `secret.key` แยกไว้ในที่ปลอดภัยอีกชุด

## แก้ปัญหา

| อาการ | สาเหตุที่พบบ่อย | ดูที่ |
|---|---|---|
| build ค้างในคิว | ไม่มี agent ที่ label ตรง หรือเต็ม | เอาเมาส์ชี้ที่งานในคิว |
| agent offline | SSH key ผิด, Java ไม่ตรง, disk เต็ม | log ของ node นั้น |
| `docker: not found` | agent ไม่มี Docker CLI | image ของ agent |
| ผ่านบ้างไม่ผ่านบ้าง | ไฟล์เก่าค้างใน workspace | ใช้ `cleanup` หรือ agent แบบใช้แล้วทิ้ง |
| `Scripts not permitted to use method` | ถูก sandbox กัน | เลี่ยงก่อน อย่ากดอนุมัติโดยไม่เข้าใจ |
| หน้าเว็บช้า | build เก่ามากเกินไป หรือ memory ไม่พอ | `buildDiscarder`, memory ของ JVM |
| ตั้งรหัสผ่านใหม่แล้วเข้าไม่ได้ | ค่ามาจาก JCasC | แก้ที่ไฟล์แล้วเปิดใหม่ |

```bash
docker compose logs --tail 100 jenkins
docker compose exec agent df -h
```

## ย้ายไป GitHub Actions

ไม่ต้องย้ายพร้อมกันทั้งหมด

1. **สำรวจ** มี job อะไร ใครใช้ รันครั้งล่าสุดเมื่อไร job ที่ไม่มีใครใช้ให้ลบ
2. **จัดกลุ่ม** ส่วนใหญ่มักซ้ำกันไม่กี่แบบ
3. **ย้ายคำสั่งออกจาก Groovy** ไปไว้ใน script เช่น `smoke-test.sh` แล้วให้ทั้งสองระบบเรียกไฟล์เดียวกัน ขั้นนี้สำคัญที่สุด
4. **รันคู่กัน** จนผลตรงกัน
5. **ย้ายความลับ** โดยเปลี่ยนเป็น OIDC ถ้าทำได้ แล้วยกเลิกของเดิม
6. **ปิดของเก่า** หลังพ้นช่วงเฝ้าดู

GitHub มีเครื่องมือช่วยแปลงชื่อ [GitHub Actions Importer](https://docs.github.com/en/actions/tutorials/migrate-to-github-actions/automated-migrations/jenkins-migration) ผลที่ได้เป็นร่าง ต้องตรวจเอง

## Lab

1. สำรอง Jenkins ตามตัวอย่าง ลบ volume แล้วกู้จนเห็นประวัติ build เดิม ระวังเรื่องกุญแจที่แยกไว้
2. เปลี่ยนเวอร์ชัน plugin หนึ่งตัวใน `plugins.txt` แล้วทดสอบก่อนใช้จริงตามขั้นตอนข้างบน
3. เขียนแผนย้าย job `demo` ไป GitHub Actions หนึ่งหน้า รวมวิธีย้อนกลับ
4. **ทำให้พัง:** เปลี่ยน `numExecutors` เป็น 1 เปิดใหม่ แล้วตั้ง pipeline เป็น `agent { label 'built-in' }` ให้แสดงรายชื่อไฟล์ใน `/var/jenkins_home/secrets` เพื่อเห็นความเสี่ยงด้วยตัวเอง ทำเฉพาะใน lab แล้วแก้กลับ

## เช็กความเข้าใจ

1. ทำไมต้องแยกเก็บ `master.key`
2. ใช้ JCasC แล้วยังต้องสำรองอะไร
3. ก่อนย้ายไป GitHub Actions ทำไมควรย้ายคำสั่งไปไว้ใน script ก่อน

<details><summary>เฉลย</summary>

1. ใครมี backup พร้อมกุญแจจะถอดรหัส credential ได้ทั้งหมด
2. ประวัติ build และ credential ที่เพิ่มในหน้าเว็บพร้อมกุญแจของมัน
3. ทั้งสองระบบเรียก script เดียวกัน จึงเทียบผลได้ และเหลือแค่เปลี่ยนตัวเรียก
</details>

[← 5.7](7-jenkinsfile.md) · [สอบจบบท 5](../05-cicd.md#สอบจบบท) · [ถัดไป: บท 6 Cloud →](../06-cloud.md)
