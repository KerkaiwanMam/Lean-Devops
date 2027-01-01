# Jenkins สำหรับฝึก

```bash
./setup.sh                                   # สร้างรหัสผ่านและ key ครั้งแรก
docker compose up --build --detach --wait    # ครั้งแรกใช้เวลาหลายนาที
./run-job.sh demo                            # รัน pipeline แล้วแสดง log
./run-job.sh features Release                # ตัวอย่างตอน 5.11 พร้อมกดอนุมัติแทน
docker compose down                          # ปิด เติม --volumes เพื่อลบข้อมูลด้วย
```

เข้า <http://localhost:8081> ชื่อ `admin` รหัสผ่านอยู่ใน `secrets/admin_password`

| ไฟล์ | หน้าที่ |
|---|---|
| `jenkins.yaml` | ตั้งค่า Jenkins ทั้งตัว (Configuration as Code) |
| `plugins.txt` | plugin และเวอร์ชัน |
| `agent/Dockerfile` | เครื่องที่รันงาน |
| [`../demo/Jenkinsfile`](../demo/Jenkinsfile) | pipeline ของแอป `demo` |
| [`features/Jenkinsfile`](features/Jenkinsfile) | ตัวอย่างประกอบตอน 5.11 |
| `library/` | shared library |
| `experiment.sh` | ทดลองคิวงาน และสำรองกับกู้คืน **แบบ `backup` จะลบ volume ของ lab นี้** แล้วกู้จาก `backup/` |

**ใช้ฝึกในเครื่องเท่านั้น** มีจุดที่ผ่อนไว้สามข้อ: dind ใช้โหมด privileged, ไม่ตรวจ SSH host key และทุกคนที่ login ทำได้ทุกอย่าง

บทเรียน: [5.10](../../lessons/cicd/10-jenkins-start.md) · [5.11](../../lessons/cicd/11-jenkinsfile.md) · [5.12](../../lessons/cicd/12-jenkins-operate.md)
