# demo: แอปย่อ URL สำหรับฝึก Docker และ CI/CD

| ไฟล์ | หน้าที่ | เรียนในตอน |
|---|---|---|
| `app.py`, `test_app.py` | แอปและ unit test | [บท 3](../../lessons/03-git-python.md) |
| `test_integration.py` | test ที่ต้องมี Redis จริง | [5.4](../../lessons/cicd/4-testing.md) |
| `requirements*.txt` | dependency ที่ระบุเวอร์ชันแน่นอน | [5.1](../../lessons/cicd/1-concepts.md) |
| `Dockerfile`, `.dockerignore` | สูตรสร้าง image | [4.2](../../lessons/docker/2-build.md) |
| `compose.yaml` | เปิดแอปพร้อม Redis | [4.5](../../lessons/docker/5-compose.md) |
| `smoke-test.sh` | ตรวจระบบที่เปิดอยู่ | [5.1](../../lessons/cicd/1-concepts.md) |
| `deploy.sh` | ขึ้นเวอร์ชันใหม่ และย้อนกลับเมื่อพัง | [5.6](../../lessons/cicd/6-deploy.md) |
| [`demo-ci.yml`](../../.github/workflows/demo-ci.yml) | pipeline | [5.2](../../lessons/cicd/2-first-workflow.md) |

```bash
docker compose up --build --detach --wait
./smoke-test.sh
docker compose down
```

| Endpoint | ผลลัพธ์ |
|---|---|
| `GET /healthz` | แอปยังตอบได้ไหม (ไม่ตรวจ Redis) |
| `GET /version` | เวอร์ชันที่รันอยู่ |
| `GET /metrics` | metric สำหรับ Prometheus |
| `POST /links` | ส่ง `{"url":"https://..."}` ได้ `id` |
| `GET /links/<id>` | พาไป URL นั้น |

แอปนี้ทำไว้ฝึก **ไม่มีระบบผู้ใช้** อย่าเปิดให้คนนอกเข้าถึง เพราะใครก็สร้างลิงก์ได้
