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

อ่านเรียงกัน แต่ละตอนมีผลลัพธ์จากการรันจริง, แบบฝึก, โจทย์ทำให้พัง และคำถามพร้อมเฉลย รวมราว 42 ชั่วโมงเมื่อทำแบบฝึกครบ ตารางเรียน 3 สัปดาห์คิดจากตอน 5.1–5.6 กับ 5.8 ซึ่งใช้ราว 25 ชั่วโมง

**พื้นฐานถึงใช้งานได้จริง**

| ตอน | เรียนแล้วทำอะไรได้ |
|---|---|
| [5.1 แนวคิดและการออกแบบ pipeline](cicd/1-concepts.md) | บอกเหตุผลของทุกขั้น และรันทุกขั้นเองได้ |
| [5.2 Workflow แรก](cicd/2-first-workflow.md) | เขียน workflow จากไฟล์เปล่า และอ่าน log ออก |
| [5.3 เครื่องมือใน Actions](cicd/3-actions.md) | ส่งค่าและไฟล์ เงื่อนไข matrix cache ใช้ซ้ำ |
| [5.4 Test ใน CI](cicd/4-testing.md) | ทดสอบกับ Redis จริง แก้ flaky บังคับก่อน merge |
| [5.5 สร้างและเผยแพร่ image](cicd/5-build-publish.md) | ได้ image ที่ทดสอบแล้วใน registry ทุกครั้งที่ merge |
| [5.6 Deploy และ rollback](cicd/6-deploy.md) | ขึ้น server ผ่าน SSH และย้อนกลับเมื่อพัง |

**ใช้กับงานจริงอย่างมั่นใจ**

| ตอน | เรียนแล้วทำอะไรได้ |
|---|---|
| [5.7 ความปลอดภัยของ pipeline](cicd/7-security.md) | รู้ว่า job ถือสิทธิ์อะไร และปิดช่องที่พบบ่อย |
| [5.8 แก้ปัญหา pipeline](cicd/8-debug.md) | หาสาเหตุเป็นลำดับ พร้อมโจทย์ซ่อม 6 ข้อ |

**เครื่องมืออื่นที่เจอในองค์กร**

| ตอน | เรียนแล้วทำอะไรได้ |
|---|---|
| [5.9 GitLab CI](cicd/9-gitlab.md) | เขียน รันในเครื่อง และแปลงไปมาได้ |
| [5.10 Jenkins: เปิดใช้](cicd/10-jenkins-start.md) | เปิด Jenkins ด้วย Docker และรู้ว่าแต่ละส่วนทำอะไร |
| [5.11 Jenkinsfile ทีละส่วน](cicd/11-jenkinsfile.md) | เขียน pipeline บน Jenkins และใช้ความลับอย่างปลอดภัย |
| [5.12 ดูแล Jenkins และย้ายออก](cicd/12-jenkins-operate.md) | อัปเดต สำรอง กู้คืน และวางแผนย้าย |

เวลาน้อย? ทำ 5.1–5.6 กับ 5.8 ให้คล่องก่อน ที่เหลือกลับมาอ่านเมื่อจะใช้

## ของจริงให้ดูตั้งแต่ตอนนี้

repo นี้มี pipeline ที่ใช้งานจริง

- ไฟล์: [`.github/workflows/demo-ci.yml`](../.github/workflows/demo-ci.yml)
- ไฟล์ทดลองประกอบบท: [`actions-lab.yml`](../.github/workflows/actions-lab.yml), [`cd-lab.yml`](../.github/workflows/cd-lab.yml), [`jenkins-lab.yml`](../.github/workflows/jenkins-lab.yml)
- lab ที่เปิดในเครื่องได้: [`labs/cicd`](../labs/cicd/README.md)
- ผลการรัน: [แท็บ Actions](https://github.com/KerkaiwanMam/Lean-Devops/actions/workflows/demo-ci.yml) กดเข้าไปดู log ของแต่ละขั้นได้

## สอบจบบท

- [ ] เขียน workflow ให้แอปอื่นตั้งแต่ไฟล์เปล่า
- [ ] PR ที่ test ไม่ผ่าน merge ไม่ได้
- [ ] merge แล้วมี image ใหม่ที่ tag ตรงกับ commit SHA
- [ ] ทำให้ test พังโดยตั้งใจ แล้ว pipeline แดงจริง
- [ ] deploy เวอร์ชันเสียแล้วระบบกลับไปเวอร์ชันเดิมเอง
- [ ] แปลง workflow เดียวกันเป็น GitLab CI และ `Jenkinsfile` ได้
- [ ] อธิบายได้ว่า pipeline ของตัวเองถือสิทธิ์อะไรบ้าง และทำไมต้องมี

[← ก่อนหน้า: Docker](04-containers.md) · [เริ่มตอน 5.1 →](cicd/1-concepts.md)
