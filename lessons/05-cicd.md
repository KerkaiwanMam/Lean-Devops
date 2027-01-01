# บทที่ 5: CI/CD

**เป้าหมาย:** สร้างสายพานที่รับโค้ด ตรวจ แพ็กเป็น image และนำขึ้นเครื่องปลายทางเอง โดยเข้าใจทุกบรรทัดและแก้เองได้เมื่อพัง

ศัพท์ทุกคำเปิดดูได้ที่ [พจนานุกรมศัพท์](../GLOSSARY.md#cicd)

## CI/CD แก้ปัญหาอะไร

ถ้าทำด้วยมือ ทุกครั้งที่แก้โค้ดต้องรัน test, build image, copy ขึ้น server และเปิดใหม่ ลืมหนึ่งขั้นก็พัง และแต่ละคนทำไม่เหมือนกัน

CI/CD คือ **ให้เครื่องทำขั้นตอนเดิม แบบเดิม ทุกครั้ง** คนเหลือหน้าที่เขียนโค้ดและตัดสินใจ

```mermaid
flowchart LR
  A[push โค้ด] --> B[Lint] --> C[Test] --> D[Build image] --> E[Smoke test]
  E --> F[(Registry)] --> G[Deploy] --> H{Healthy?}
  H -- ใช่ --> I[ใช้งาน]
  H -- ไม่ --> J[Rollback]
```

ขั้น Lint ถึง Smoke test คือ **CI** หลังจากนั้นคือ **CD**

## บทย่อย

| ตอน | เรียนแล้วทำอะไรได้ |
|---|---|
| [5.1 แนวคิดและการออกแบบ pipeline](cicd/1-concepts.md) | อธิบายได้ว่าแต่ละขั้นมีไว้ทำไม และควรเรียงอย่างไร |
| [5.2 GitHub Actions ทีละบรรทัด](cicd/2-github-actions.md) | เขียน workflow ที่ทดสอบโค้ดเองทุกครั้ง |
| [5.3 สร้างและเผยแพร่ image](cicd/3-build-publish.md) | ได้ image ที่ทดสอบแล้วใน registry ทุกครั้งที่ merge |
| [5.4 Deploy และ rollback](cicd/4-deploy.md) | ขึ้นเครื่องปลายทางเอง และย้อนกลับเมื่อพัง |
| [5.5 แก้ปัญหา ความปลอดภัย และเครื่องมืออื่น](cicd/5-debug-security.md) | หาสาเหตุที่ pipeline แดง และอ่าน GitLab CI ออก |
| [5.6 Jenkins: เปิดใช้และรัน pipeline แรก](cicd/6-jenkins-start.md) | เปิด Jenkins ด้วย Docker และรู้ว่าแต่ละส่วนทำอะไร |
| [5.7 Jenkinsfile ทีละส่วน](cicd/7-jenkinsfile.md) | เขียน pipeline บน Jenkins และใช้ความลับอย่างปลอดภัย |
| [5.8 ดูแล Jenkins และย้ายออก](cicd/8-jenkins-operate.md) | อัปเดต สำรอง แก้ปัญหา และวางแผนย้าย |

## ของจริงให้ดูตั้งแต่ตอนนี้

repo นี้มี pipeline ที่ใช้งานจริง

- ไฟล์: [`.github/workflows/demo-ci.yml`](../.github/workflows/demo-ci.yml)
- ผลการรัน: [แท็บ Actions](https://github.com/KerkaiwanMam/Lean-Devops/actions/workflows/demo-ci.yml) กดเข้าไปดู log ของแต่ละขั้นได้

## สอบจบบท

- [ ] เขียน workflow ให้แอปอื่นตั้งแต่ไฟล์เปล่า
- [ ] PR ที่ test ไม่ผ่าน merge ไม่ได้
- [ ] merge แล้วมี image ใหม่ที่ tag ตรงกับ commit SHA
- [ ] deploy เวอร์ชันเสียแล้วระบบกลับไปเวอร์ชันเดิมเอง
- [ ] แปลง workflow เดียวกันเป็น GitLab CI และ `Jenkinsfile` ได้
- [ ] อธิบายได้ว่า pipeline ของตัวเองถือสิทธิ์อะไรบ้าง และทำไมต้องมี

[← ก่อนหน้า: Docker](04-containers.md) · [เริ่มตอน 5.1 →](cicd/1-concepts.md)
