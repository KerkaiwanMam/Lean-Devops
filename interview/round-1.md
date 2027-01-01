# คำถามสัมภาษณ์ รอบ 1: DevOps, Git, Docker, Jenkins

ตอบออกเสียงก่อนเปิดดู ใช้เวลาข้อละไม่เกิน 2 นาที แล้วยกตัวอย่างจาก lab ที่ทำเอง เฉลยเป็น **โครงคำตอบ** ไม่ใช่บทให้ท่อง

## DevOps

**1. DevOps คืออะไร ตอบโดยไม่ใช้ชื่อเครื่องมือ**

<details><summary>โครงคำตอบ</summary>

วิธีทำงานที่ให้คนสร้างกับคนดูแลรับผิดชอบร่วมกัน ส่งทีละน้อย บ่อย ๆ มีเครื่องตรวจให้ และวัดผล เพื่อให้เร็วและเสถียรไปพร้อมกัน ปิดด้วยตัวอย่างหนึ่งเรื่อง

**มักถามต่อ:** วัดอย่างไรว่าทำได้ดี → DORA metrics
</details>

**2. ทีม deploy เดือนละครั้งและพังทุกครั้ง จะเริ่มจากตรงไหน**

<details><summary>โครงคำตอบ</summary>

อย่าตอบเป็นชื่อเครื่องมือ เริ่มจากดูเส้นทางจาก commit ถึง production ว่ารอตรงไหนและพังเพราะอะไร แล้วแก้คอขวดเดียวก่อน มักเป็น test อัตโนมัติกับวิธี rollback จากนั้นลดขนาดแต่ละครั้ง วัดก่อนและหลัง
</details>

**3. DevOps กับ SRE ต่างกันอย่างไร**

<details><summary>โครงคำตอบ</summary>

SRE เน้นความเสถียรที่วัดได้ เช่น SLO และ error budget DevOps กว้างกว่าและเน้นการส่งมอบ งานจริงทับซ้อนกัน
</details>

## Git

**4. merge กับ rebase ต่างกันอย่างไร เมื่อไรไม่ควร rebase**

<details><summary>โครงคำตอบ</summary>

merge เก็บประวัติจริง rebase สร้าง commit ใหม่เรียงต่อกัน รหัสจึงเปลี่ยน ไม่ rebase สิ่งที่คนอื่นใช้ต่อแล้ว
</details>

**5. มีคน push AWS key ขึ้น repo สาธารณะ ทำอะไรใน 10 นาทีแรก**

<details><summary>โครงคำตอบ</summary>

ปิด key ทันที → ดู CloudTrail ว่าถูกใช้ทำอะไรและสร้างอะไรไว้ → แจ้งทีมความปลอดภัย → ออก key ใหม่ให้ระบบที่ต้องใช้ → ภายหลังค่อยล้างประวัติและป้องกันซ้ำ จุดตัดสินคือ **ลำดับ** ถ้าเริ่มด้วยการลบ commit ถือว่าพลาด
</details>

**6. production พังหลังรวม 30 commit หาตัวต้นเหตุอย่างไร**

<details><summary>โครงคำตอบ</summary>

rollback ก่อนเพื่อให้ลูกค้าใช้ได้ แล้วค่อย `git bisect` กับ test ที่จำลองปัญหาได้ ประมาณ 5 ครั้งก็เจอ
</details>

## Docker

**7. container ต่างจาก VM อย่างไร**

<details><summary>โครงคำตอบ</summary>

container คือ process ที่แยกด้วย namespace และจำกัดด้วย cgroup ใช้ kernel ร่วมกับเครื่อง จึงเปิดเร็วและเบา แต่กั้นน้อยกว่า VM ที่มี kernel ของตัวเอง

**มักถามต่อ:** root ใน container คือ root จริงไหม → ใช่ UID เดียวกัน ถ้าไม่เปิด user namespace แต่ capability ถูกจำกัด
</details>

**8. ทำ image ให้เล็กและ build เร็วขึ้นอย่างไร**

<details><summary>โครงคำตอบ</summary>

เร็ว: เรียง layer ให้ dependency มาก่อนโค้ด, `.dockerignore`, cache mount เล็ก: multi-stage, base image ที่เล็กลง เสริมด้วยตัวเลขที่วัดเอง เช่น Go จาก 448 MB เหลือ 8 MB แต่แอป Python แทบไม่ลด แสดงว่าเราวัด ไม่ได้ท่อง
</details>

**9. `CMD` กับ `ENTRYPOINT` ต่างกันอย่างไร**

<details><summary>โครงคำตอบ</summary>

ต่อกันเป็นคำสั่งเดียว `CMD` ถูกแทนด้วยสิ่งที่พิมพ์ท้าย `docker run` แล้วเล่าเรื่อง exec form กับ `SIGTERM`
</details>

**10. container ขึ้นแล้วดับทันที ไล่อย่างไร**

<details><summary>โครงคำตอบ</summary>

`docker ps -a` ดู exit code → `docker logs` → `docker inspect` ดู OOMKilled และค่าที่ตั้ง → เปิด shell แทนด้วย `--entrypoint sh` แล้วแปล code: 127 ไม่เจอคำสั่ง, 126 ไม่มีสิทธิ์รัน, 137 ถูก kill
</details>

**11. แอปต่อ database ใน Compose ไม่ได้**

<details><summary>โครงคำตอบ</summary>

แยกจาก error ก่อน หาชื่อไม่เจอคือเรื่อง network หรือสะกดผิด `refused` คือไปถึงแล้วแต่ไม่มีใครฟัง ตรวจว่าใช้ `localhost` ผิดไหม อยู่ network เดียวกันไหม และรอ healthcheck หรือยัง
</details>

**12. server ที่รัน Docker disk เต็มตอนตีสาม**

<details><summary>โครงคำตอบ</summary>

`df -h` และ `docker system df` หาตัวที่โต มักเป็น log ไม่จำกัดขนาดหรือ image เก่า คืนพื้นที่แบบปลอดภัยก่อน เช่น `docker image prune` **ไม่แตะ volume** แล้วแก้ถาวรด้วยการหมุน log, ตั้งงานลบ image และ alert ที่ 80%
</details>

**13. จะเก็บรหัสผ่าน database ให้ container อย่างไร**

<details><summary>โครงคำตอบ</summary>

ไม่อยู่ใน image และ repo ส่งตอนรันเป็นไฟล์ผ่าน secret ดีกว่า environment variable ที่เห็นได้จาก `docker inspect` ระบบใหญ่ใช้ตู้เก็บความลับที่หมุนรหัสและมีบันทึกการเข้าถึง
</details>

## Jenkins และ CI/CD

**14. ทำไมไม่ควรรัน build บน Jenkins controller**

<details><summary>โครงคำตอบ</summary>

build อ่านไฟล์ใน `JENKINS_HOME` ได้รวมถึงความลับ และแย่งทรัพยากรจนทั้งระบบล่ม ตั้ง executor เป็น 0 แล้วใช้ agent
</details>

**15. เลือก Jenkins หรือ GitHub Actions**

<details><summary>โครงคำตอบ</summary>

ขึ้นกับเงื่อนไข โค้ดอยู่ไหน, network ปิดไหม, มีคนดูแล server ไหม, มี pipeline เดิมเท่าไร โปรเจกต์ใหม่บน GitHub เลือก Actions เพราะภาระน้อยกว่า ระบบเดิมที่ใหญ่ไม่ควรย้ายเพราะกระแส ให้มีเหตุผลเรื่องต้นทุน
</details>

**16. pipeline ใช้เวลา 30 นาที ทำให้เร็วขึ้นอย่างไร**

<details><summary>โครงคำตอบ</summary>

ดูเวลาแต่ละขั้นก่อน แล้วเลือก: cache dependency และ layer, รันพร้อมกัน, เอาขั้นที่เร็วและพังบ่อยขึ้นก่อน, แยก test ช้าไปรันเป็นรอบ ไม่ตัด test ทิ้งเพื่อให้เร็ว
</details>

## ให้คะแนนตัวเอง

| คะแนน | เกณฑ์ |
|---|---|
| 0 | ตอบไม่ได้ |
| 1 | รู้คำจำกัดความ |
| 2 | อธิบายเหตุผลและข้อแลกเปลี่ยนได้ |
| 3 | มีตัวอย่างที่ทำเอง พร้อมตัวเลขหรือ error ที่เจอ |

ข้อที่ได้ 0–1 ให้กลับไปทำ lab ไม่ใช่อ่านซ้ำ
