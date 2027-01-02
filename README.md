# แผนการศึกษา DevOps ภาคเทคนิค

แผนนี้พาจากพื้นฐาน Linux ไปจนถึงการส่งแอปขึ้น Kubernetes อย่างอัตโนมัติ ปลอดภัย และวัดผลได้ มีทั้งหมด 12 บท ทุกบทต่อยอดจาก **แอปตัวเดียวกัน** เมื่อเรียนจบจะได้ระบบครบวงจรหนึ่งระบบไว้เป็น portfolio

- เรียนเพื่อย้ายสายงาน: อ่าน [CAREER.md](CAREER.md) คู่กัน มีช่วงเวลาที่ควรเริ่มสมัคร, portfolio และคำถามสัมภาษณ์
- เจอศัพท์ที่ไม่รู้จัก: เปิด [พจนานุกรมศัพท์ฉบับเข้าใจง่าย](GLOSSARY.md)
- อยากลงมือเลย: เริ่มที่ [Docker](lessons/04-containers.md) และ [CI/CD](lessons/05-cicd.md) ซึ่งละเอียดที่สุด มี[แอปตัวอย่าง](labs/demo)ที่รันได้จริง
- ซ้อมสัมภาษณ์: [รอบ 1](interview/round-1.md) DevOps, Git, Docker และ Jenkins · [รอบ 2](interview/round-2.md) AWS · [รอบ 3](interview/round-3.md) storage, database และ HA · [รอบ 4](interview/round-4.md) Terraform · [รอบ 5](interview/round-5.md) Kubernetes · [รอบ 6](interview/round-6.md) GitOps และ EKS · [รอบ 7](interview/round-7.md) Observability
- เนื้อหาที่กำลังจะเพิ่ม (security และ monitoring บน AWS, E2E project): ดู [แผน 10 รอบ](CONTENT-PLAN.md)
- แผนเปลี่ยนบทเรียนเป็นเว็บ: ดู [แผนทำเว็บ](WEB-PLAN.md)
- ข้อมูลตรวจสอบล่าสุด: 2 มกราคม 2027 สำหรับ Observability และ EKS, 1 มกราคม 2027 สำหรับ Git, Docker, CI/CD, AWS, Terraform, Kubernetes และ GitOps ส่วนที่เหลือ 27 ธันวาคม 2026
- แหล่งอ้างอิงทั้งหมด พร้อมข้อจำกัดในการตรวจสอบ: [RESOURCES.md](RESOURCES.md)

## DevOps คืออะไร และต้องเก่งเรื่องอะไร

DevOps ไม่ใช่ชื่อเครื่องมือ แต่เป็นวิธีทำงานที่ให้ทีมส่งซอฟต์แวร์ได้ **เร็วและเสถียรไปพร้อมกัน** งานวิจัยของ DORA พบว่าสองอย่างนี้ไปด้วยกัน ทีมที่เก่งมักทำได้ดีทุกตัวชี้วัด ส่วนทีมที่อ่อนก็มักแย่ทุกตัว ([DORA metrics](https://dora.dev/guides/dora-metrics/))

ทักษะแบ่งได้ 5 กลุ่ม:

| กลุ่มทักษะ | สิ่งที่ต้องทำเป็น | เครื่องมือหลักในแผนนี้ | บท |
|---|---|---|---|
| **พื้นฐานระบบ** | ใช้ Linux, แก้ปัญหา network, เขียน script | Bash, systemd, Python, Git | 1–3 |
| **ส่งมอบซอฟต์แวร์** | สร้าง image, ทดสอบและ deploy อัตโนมัติ | Docker, GitHub Actions, Jenkins, Argo CD | 4, 5, 9 |
| **โครงสร้างพื้นฐาน** | สร้างและจัดการ cloud ด้วยโค้ด, ดูแล cluster | AWS, Terraform, Ansible, Kubernetes | 6–8 |
| **ความเสถียร** | วัดผล, ตั้ง alert ที่มีความหมาย, รับมือ incident | Prometheus, Grafana, OpenTelemetry | 10 |
| **ความปลอดภัย** | จัดการ secret และสิทธิ์, ป้องกัน supply chain | OIDC, Trivy, SBOM, SLSA | 11 และแทรกทุกบท |

## ลำดับการเรียน

```mermaid
flowchart LR
  A[0 แนวคิด] --> B[1 Linux] --> C[2 Network] --> D[3 Git + Python]
  D --> E[4 Container] --> F[5 CI/CD]
  F --> G[6 Cloud] --> H[7 IaC]
  H --> I[8 Kubernetes] --> J[9 GitOps]
  J --> K[10 Observability + SRE] --> L[11 DevSecOps]
```

ลำดับนี้ใกล้เคียงกับที่ [roadmap.sh](https://roadmap.sh/devops/how-to-become-devops-engineer) แนะนำ คือ ภาษาโปรแกรม → Linux → Git → network → container → cloud → CI/CD ผมปรับสองจุด:

- **CI/CD มาก่อน cloud** เพราะฝึกบน GitHub ได้ทันที ไม่ต้องเปิดบัญชี cloud
- **Kubernetes มาหลัง container, network และ IaC** เพราะปัญหาใน Kubernetes ส่วนใหญ่คือปัญหาของสามเรื่องนี้

## ตารางเรียน

เวลาเป็นค่าประมาณของผม ตั้งอยู่บนสมมติฐานว่าเริ่มจากพื้นฐานน้อยและเรียนสัปดาห์ละ 8–10 ชั่วโมง ถ้าทำ lab และตอบคำถามท้ายบทได้แล้ว ข้ามไปบทถัดไปได้เลย

| ✓ | บทเรียน | สัปดาห์ | ผลงานที่ต้องได้ |
|---|---|---|---|
| ☐ | [Intro DevOps](lessons/intro-devops.md) และ [0. แนวคิดและตัวชี้วัด](lessons/00-foundations.md) | 1 | แผนผังเส้นทางของโค้ดจาก commit ถึงผู้ใช้ |
| ☐ | [1. Linux และ shell](lessons/01-linux.md) | 1–3 | service ที่รันด้วย systemd และ script ตรวจเครื่อง |
| ☐ | [2. Networking](lessons/02-networking.md) | 4–5 | reverse proxy + HTTPS และบันทึกการไล่ปัญหา |
| ☐ | **[3. Git และ Python](lessons/03-git-python.md)** (Git 3 ตอน) | 6–7 | แอป `demo` พร้อม test และ pull request แรก |
| ☐ | **[4. Docker](lessons/04-containers.md)** (10 ตอน) | 8–10 | แอปพร้อม database ที่เปิดด้วยคำสั่งเดียว |
| ☐ | **[5. CI/CD](lessons/05-cicd.md)** (12 ตอน) | 11–13 | pipeline ที่ทดสอบ สร้าง image และ rollback ได้เอง |
| ☐ | **[6. Cloud (AWS)](lessons/06-cloud.md)** (11 ตอน) | 14–17 | แอปหลายเครื่องใน VPC ที่ออกแบบเอง เครื่องหนึ่งล่มแล้วยังใช้ได้ |
| ☐ | **[7. Infrastructure as Code](lessons/07-iac.md)** (10 ตอน) | 18–21 | ลบและสร้างระบบของบท 6 ใหม่ด้วยคำสั่งเดียว |
| ☐ | **[8. Kubernetes](lessons/08-kubernetes.md)** (16 ตอน) | 22–26 | แอปบน cluster ที่ update โดยไม่ล่ม และบันทึกการขึ้น EKS จริงหนึ่งวัน |
| ☐ | **[9. GitOps และการปล่อยเวอร์ชัน](lessons/09-gitops.md)** (10 ตอน) | 27–30 | deploy และ rollback ผ่าน Git เท่านั้น และเวอร์ชันที่เสียถอยเอง |
| ☐ | **[10. Observability และ SRE](lessons/10-observability-sre.md)** (12 ตอน) | 31–34 | SLO, dashboard, alert ที่มี test และ postmortem ที่จับเวลาจริง |
| ☐ | [11. DevSecOps](lessons/11-devsecops.md) | 35 | pipeline ที่สแกน เซ็น และตรวจ image |
| ☐ | Capstone (ด้านล่าง) | 36 | repo สาธารณะที่คนอื่นทำตามได้ |

**ถ้าเรียนเพื่อย้ายสาย** เริ่มสมัครงานได้หลังจบบท 8 แล้วเรียนบท 9–11 ไประหว่างสัมภาษณ์

**ถ้าเรียนเสริมงานเดิมและมีเวลาน้อย** ให้เก็บบท 1–5 และ 7 ก่อน ใช้ได้แม้ทีมจะไม่ได้ใช้ Kubernetes

## วิธีเรียนแต่ละบท

1. อ่านเนื้อหา แล้วเปิดเอกสารต้นทางเฉพาะหัวข้อที่ยังไม่เข้าใจ
2. ทำ lab โดยพิมพ์เอง ไม่ copy ทั้งก้อน
3. **ทำให้พังโดยตั้งใจ** ตามโจทย์ในแต่ละบท แล้วจดว่าอาการเป็นอย่างไรและหาสาเหตุเจอได้อย่างไร งาน DevOps จริงคือการไล่ปัญหา
4. ตอบคำถามท้ายบทจากความจำก่อนเปิดเฉลย แล้วกลับมาตอบซ้ำอีกครั้งหลังผ่านไปหนึ่งสัปดาห์

## Capstone

รวมทุกบทเป็นระบบเดียว ถือว่าผ่านเมื่อครบทุกข้อ:

- [ ] คนอื่น clone repo แล้วสร้างระบบทั้งหมดขึ้นมาได้จาก README
- [ ] merge เข้า `main` แล้วขึ้นระบบเองโดยไม่มีใครรันคำสั่งบน server
- [ ] ปล่อยเวอร์ชันเสียแล้ว rollback ได้ผ่าน Git
- [ ] มี SLO หนึ่งข้อ และ alert ที่ผูกกับ error budget
- [ ] ไม่มี key ระยะยาวเก็บอยู่ใน repo หรือใน CI
- [ ] มี postmortem จากเหตุขัดข้องที่จำลองขึ้น 1 ฉบับ
- [ ] วัด DORA metrics ของตัวเองได้อย่างน้อย 2 ตัว
- [ ] สั่งลบทรัพยากรบน cloud ทั้งหมดได้ และตรวจแล้วว่าไม่เหลือค่าใช้จ่าย

## Certification (ไม่บังคับ)

ใช้ exam guide เป็น checklist ได้ฟรีแม้ไม่สอบ ตารางเรียงตามบทที่ควรเรียนจบก่อน ถ้าย้ายสายให้เลือกใบเดียวตาม [CAREER.md](CAREER.md#ใบรับรอง):

| ใบรับรอง | สอบหลังบท | ขอบเขตจากผู้จัดสอบ |
|---|---|---|
| [Terraform Associate (004)](https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-review-004) | 7 | ปรนัย 1 ชั่วโมง อิง Terraform 1.12 อายุ 2 ปี |
| [CKA](https://www.cncf.io/training/certification/cka/) | 8 | Troubleshooting 30%, Cluster Architecture 25%, Services & Networking 20%, Workloads & Scheduling 15%, Storage 10% |
| [AWS DevOps Engineer Professional (DOP-C02)](https://docs.aws.amazon.com/aws-certification/latest/devops-engineer-professional-02/devops-engineer-professional-02.html) | 11 และมีประสบการณ์จริง | SDLC Automation 22%, Config Mgmt & IaC 17%, Security 17%, Resilient Solutions 15%, Monitoring 15%, Incident Response 14% |

ตรวจหน้าทางการอีกครั้งก่อนสมัคร เพราะเวอร์ชันและเนื้อหาข้อสอบเปลี่ยนได้

## เรียนต่อหลังจบแผน

- **Platform engineering**: สร้างแพลตฟอร์มภายในให้ทีมพัฒนาใช้เองได้ รายงาน DORA 2025 ระบุว่า 90% ขององค์กรที่สำรวจนำแนวทางนี้ไปใช้แล้ว ([รายงาน DORA 2025](https://dora.dev/dora-report-2025/))
- **AI ในงาน DevOps**: รายงานเดียวกันสรุปว่า AI *ขยาย* สิ่งที่ทีมเป็นอยู่แล้ว ทีมที่พื้นฐานดีจะดีขึ้น ทีมที่ระบบพันกันแทบไม่ได้ประโยชน์ ใช้ AI ช่วยเรียนได้ แต่ต้องอธิบายทุกบรรทัดที่นำไปใช้ได้
