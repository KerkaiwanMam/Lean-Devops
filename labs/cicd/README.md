# labs/cicd: lab ของบท 5

| โฟลเดอร์ | ใช้ทำอะไร | ตอน |
|---|---|---|
| [`server/`](server) | registry และ server จำลอง ฝึก deploy ผ่าน SSH | [5.6](../../lessons/cicd/6-deploy.md) |
| [`drills/`](drills/README.md) | workflow ที่พัง 6 ข้อ พร้อม log จริงและเฉลย | [5.8](../../lessons/cicd/8-debug.md) |
| [`gitlab/`](gitlab/.gitlab-ci.yml) | pipeline เดียวกันแบบ GitLab CI | [5.9](../../lessons/cicd/9-gitlab.md) |

Jenkins อยู่ที่ [`labs/jenkins`](../jenkins/README.md) ส่วนตัวอย่างของ GitHub Actions อยู่ใน [`.github/workflows`](../../.github/workflows)

```bash
cd labs/cicd/server
./up.sh                          # เปิด registry และ server
./release.sh v1                  # build, push, deploy
./release.sh v2 --broken         # เวอร์ชันเสีย ต้องย้อนกลับเอง
docker compose down --volumes    # ปิดและลบ
```

server จำลองใช้โหมด privileged **เปิดในเครื่องฝึกเท่านั้น** ทุก port เปิดเฉพาะ `127.0.0.1` และ key อยู่ใน `keys/` ซึ่งไม่ถูก commit
