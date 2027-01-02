# แผนเพิ่มเนื้อหา 10 รอบ

แต่ละรอบเจาะเรื่องเดียวให้ลึกแบบเดียวกับบท [Docker](lessons/04-containers.md) และ [CI/CD](lessons/05-cicd.md) ที่ทำเสร็จแล้ว ข้อมูลอ้างอิงตรวจเมื่อ 27 ธันวาคม 2026

## หัวข้อที่ขอมา มีแล้วแค่ไหน

✅ ละเอียดแล้ว · 🟡 มีแบบย่อ · ❌ ยังไม่มี

| หัวข้อ | ตอนนี้ | จะลงลึกในรอบ |
|---|---|---|
| Intro DevOps | ✅ [Intro](lessons/intro-devops.md) และ [บท 0](lessons/00-foundations.md) | – |
| CI ด้วย GitHub Actions | ✅ [บท 5](lessons/05-cicd.md) เขียนใหม่เป็น 12 ตอน | – |
| Docker | ✅ [บท 4](lessons/04-containers.md) เขียนใหม่เป็น 10 ตอน | – |
| Git | ✅ [บท 3](lessons/03-git-python.md) | – |
| Jenkins | ✅ [5.10–5.12](lessons/cicd/10-jenkins-start.md) | – |
| AWS fundamentals, IAM, VPC, EC2 | ✅ [6.1–6.5](lessons/06-cloud.md) | – |
| S3, EBS, EFS, database | ✅ [6.6–6.8](lessons/aws/6-s3.md) | – |
| Load balancing, Auto Scaling, Route 53, CloudFront | ✅ [6.9–6.11](lessons/aws/9-load-balancing.md) | – |
| Terraform, CloudFormation, Ansible | ✅ [บท 7](lessons/07-iac.md) เขียนใหม่เป็น 10 ตอน | – |
| Kubernetes, Kustomize, Helm | ✅ [บท 8](lessons/08-kubernetes.md) เขียนใหม่เป็น 11 ตอน | – |
| GitOps, canary, การเปลี่ยน database | ✅ [บท 9](lessons/09-gitops.md) เขียนใหม่เป็น 10 ตอน | – |
| ECR, ECS, EKS | ✅ [8.12–8.16](lessons/k8s/12-aws-choices.md) ยังไม่ได้รันบน AWS จริง | – |
| Observability, SLO, alert, incident | ✅ [บท 10](lessons/10-observability-sre.md) เขียนใหม่เป็น 12 ตอน | – |
| AWS security และ monitoring | 🟡 [บท 11](lessons/11-devsecops.md) เป็นหลักทั่วไป ยังไม่มีบริการของ AWS เช่น CloudWatch | 7 |
| Deployment และ migration | 🟡 deploy มีแล้ว migration ยังไม่มี | 8 |
| E2E project | 🟡 มีแค่ [checklist](README.md#capstone) | 9 |
| เตรียมสัมภาษณ์ | 🟡 [CAREER.md](CAREER.md#ซ้อมสัมภาษณ์) มี 9 คำถาม และ[ชุดรอบ 1](interview/round-1.md) 16 คำถาม, [รอบ 2](interview/round-2.md) 14 คำถาม, [รอบ 3](interview/round-3.md) 14 คำถาม, [รอบ 4](interview/round-4.md) 14 คำถาม, [รอบ 5](interview/round-5.md) 14 คำถาม, [รอบ 6](interview/round-6.md) 22 คำถาม, [รอบ 7](interview/round-7.md) 14 คำถาม (เฉพาะ Observability) | ทุกรอบ และ 10 |

## หัวข้อที่ยังขาด และผมเพิ่มให้

เทียบกับขอบเขตข้อสอบ [CloudOps Engineer (SOA-C03)](https://docs.aws.amazon.com/aws-certification/latest/sysops-administrator-associate-03/sysops-administrator-associate-03.html), [Solutions Architect (SAA-C03)](https://docs.aws.amazon.com/aws-certification/latest/solutions-architect-associate-03/solutions-architect-associate-03.html) และคำถามสัมภาษณ์ที่พบซ้ำ

| เพิ่ม | ทำไมต้องรู้ | รอบ |
|---|---|---|
| **Linux และ networking ในงานจริง** | ปัญหา EC2 และ VPC ส่วนใหญ่คือปัญหาสองเรื่องนี้ | 2 |
| **Database** (RDS, DynamoDB, ElastiCache) | แทบทุกระบบมี และเป็นส่วนที่กู้ยากที่สุด | 3 |
| **CloudFront และ ACM** (CDN และ certificate) | คู่กับ Route 53 เสมอ | 3 |
| **CloudFormation** | อยู่ในข้อสอบ และหลายบริษัทใช้แทน Terraform | 4 |
| **ECR และ ECS/Fargate** | ทางเลือกที่ง่ายกว่า Kubernetes และมักถูกถามให้เทียบ | 6 |
| **Helm และ GitOps** | วิธีติดตั้งและ deploy บน Kubernetes ที่ใช้กันทั่วไป | 6 |
| **Systems Manager และ Secrets Manager** | เข้าเครื่องโดยไม่เปิด SSH และเก็บค่าลับ | 2, 7 |
| **CloudTrail, Config, GuardDuty, KMS** | ตอบได้ว่าใครทำอะไร และมีสิ่งผิดปกติไหม | 7 |
| **SLO, incident และ postmortem** | แยกคนใช้เครื่องมือเป็นออกจากคนดูแลระบบเป็น | 7 |
| **Backup และ disaster recovery** | ต้องตอบได้ว่ากู้คืนใช้เวลาเท่าไร และข้อมูลหายแค่ไหน | 8 |
| **ค่าใช้จ่าย (FinOps)** | คิดเป็น 20% ของข้อสอบ SAA และกันบิลบานตอนเรียน | 2 และทุกรอบ, 8 |
| **Serverless และ queue** (Lambda, SQS, SNS, EventBridge) | ใช้เชื่อมระบบและทำงานอัตโนมัติ | 8 |
| **หลายบัญชี** (AWS Organizations) | บริษัทแยกบัญชี dev กับ prod | 7 |
| **ออกแบบระบบ และคำถามเชิงพฤติกรรม** | รอบสัมภาษณ์มักมีทั้งสองอย่าง | 10 |

**ตั้งใจยังไม่ใส่:** service mesh, multi-cloud, การเขียน Kubernetes operator และ AI/ML บน AWS เรียนหลังได้งานเมื่อต้องใช้ จะคุ้มกว่า

## ภาพรวม 10 รอบ

```mermaid
flowchart LR
  D[มีแล้ว: Docker + GitHub Actions] --> R1[1 Intro, Git, Jenkins]
  R1 --> R2[2 AWS แกนหลัก] --> R3[3 AWS storage และ HA] --> R4[4 Terraform]
  R4 --> R5[5 Kubernetes] --> R6[6 K8s บน AWS + GitOps]
  R6 --> R7[7 Security + Monitoring] --> R8[8 Migration, DR, Cost]
  R8 --> R9[9 E2E project] --> R10[10 สัมภาษณ์]
```

ชั่วโมงคือเวลาเรียนของคุณโดยประมาณ รวม lab

| รอบ | ชั่วโมง | ผลงานที่ได้ |
|---|---|---|
| 1 | 12 | pipeline ของ `demo` บน Jenkins |
| 2 | 20 | แอปบน EC2 ใน VPC ที่ออกแบบเอง |
| 3 | 20 | แอปหลายเครื่องหลัง load balancer ที่เครื่องหนึ่งล่มแล้วยังใช้ได้ |
| 4 | 32 | ระบบของรอบ 2–3 ที่สร้างและลบได้ด้วยคำสั่งเดียว |
| 5 | 37 | แอปบน Kubernetes ที่ update โดยไม่ล่ม |
| 6 | 43 | GitOps 31 ชั่วโมง และแอปบน EKS 12 ชั่วโมง (เสร็จแล้ว) |
| 7 | 48 | Observability 36 ชั่วโมง (เสร็จแล้ว) และรายงานตรวจความปลอดภัยบน AWS 12 ชั่วโมง |
| 8 | 12 | แผนย้ายระบบ และผลซ้อมกู้คืนที่จับเวลาจริง |
| 9 | 24 | โปรเจกต์ครบวงจรสำหรับ portfolio |
| 10 | 12 | คลังคำถามพร้อมคำตอบของตัวเอง |

รวมประมาณ 260 ชั่วโมง หรือราว 29 สัปดาห์ที่ 9 ชั่วโมงต่อสัปดาห์ ไม่รวมบท Docker และ CI/CD **เริ่มสมัครงานได้หลังรอบ 6** ไม่ต้องรอจบรอบ 10

---

## รอบ 1: Intro DevOps, Git และ Jenkins ✅ เสร็จแล้ว

เริ่มอ่านที่ [Intro DevOps](lessons/intro-devops.md) → [Git](lessons/03-git-python.md) → [Docker 4.6–4.10](lessons/docker/6-advanced-build.md) → [Jenkins](lessons/cicd/10-jenkins-start.md) รอบนี้เพิ่ม Docker เชิงลึก 4 ตอนตามที่ขอ นอกเหนือจากรายการข้างล่าง

1. **DevOps ในชีวิตจริง:** วงจร plan ถึง monitor, หน้าที่ของ DevOps, SRE, Platform และ Cloud Engineer, หนึ่งวันของคนทำงาน
2. **Git เชิงลึก:** commit กับ branch ทำงานอย่างไรข้างใน, merge กับ rebase, แก้ conflict, กู้งานที่หาย, GitHub Flow เทียบ GitFlow
3. **Jenkins พื้นฐาน:** controller กับ agent, ติดตั้งด้วย Docker, job แรก
4. **Jenkinsfile:** stages, credentials, parallel, shared library, webhook
5. **ดูแล Jenkins:** plugin, สิทธิ์, backup และการย้ายไป GitHub Actions

**ลงลึก:** สร้าง pipeline ของ `demo` ทั้งบน Jenkins และ GitHub Actions แล้วเทียบเวลา ความยาก และภาระดูแล

## รอบ 2: AWS แกนหลัก ✅ เสร็จแล้ว

เริ่มอ่านที่ [บท 6](lessons/06-cloud.md) lab อยู่ใน [`labs/aws`](labs/aws)

1. **Fundamentals:** Region, Availability Zone, shared responsibility, CLI, ตั้งงบและแจ้งเตือน
2. **IAM:** user, group, role, policy, ลำดับการตัดสินสิทธิ์, อ่าน policy ทีละบรรทัด, แก้ `AccessDenied`
3. **VPC:** CIDR, subnet, route table, Internet Gateway, NAT Gateway, security group เทียบ network ACL, VPC endpoint
4. **EC2:** instance type, AMI, user data, key pair, Session Manager, Spot เทียบ On-Demand
5. **Linux บน EC2:** systemd, disk, log และการไล่ปัญหา network เป็นชั้น

**ลงลึก:** "EC2 เข้าไม่ได้" 8 สาเหตุ พร้อมวิธีพิสูจน์แต่ละข้อ

## รอบ 3: Storage, database และ high availability ✅ เสร็จแล้ว

เริ่มอ่านที่ [6.6 S3](lessons/aws/6-s3.md) lab ในเครื่องอยู่ใน [`labs/ha`](labs/ha) และ [`labs/database`](labs/database) ส่วนบน AWS อยู่ใน [`labs/aws`](labs/aws)

1. **S3:** bucket policy, versioning, lifecycle, storage class, presigned URL, กันข้อมูลหลุดเป็นสาธารณะ
2. **EBS เทียบ EFS เทียบ S3:** เลือกอย่างไร, snapshot, ขยาย disk ขณะใช้งาน
3. **Database:** RDS Multi-AZ เทียบ read replica, backup, DynamoDB เทียบ RDS, ElastiCache
4. **Load balancing:** ALB เทียบ NLB, target group, health check, TLS
5. **Auto Scaling:** launch template, scaling policy, เปลี่ยนเครื่องโดยไม่ล่ม
6. **Route 53, CloudFront, ACM:** record, routing policy, CDN, certificate

**ลงลึก:** ปิดเครื่องทีละเครื่องระหว่างยิง request แล้ววัดว่ามี request เสียกี่ครั้ง

## รอบ 4: Terraform และ IaC ✅ เสร็จแล้ว

เริ่มอ่านที่ [บท 7](lessons/07-iac.md) lab อยู่ใน [`labs/terraform`](labs/terraform/README.md), [`labs/cloudformation`](labs/cloudformation) และ [`labs/ansible`](labs/ansible) ทั้งหมดรันบน AWS จำลองหรือใน Docker ไม่ต้องมีบัญชี

1. **ภาษา HCL:** resource, variable, output, data source, `for_each`
2. **State:** remote state, locking, `import`, `moved`, แก้ drift และกู้ state
3. **Module และหลาย environment:** ออกแบบ module, แยก dev กับ prod
4. **Test และ CI:** `terraform test`, plan ใน PR, OIDC, ตรวจความปลอดภัย
5. **CloudFormation และ Ansible:** อ่านออก เขียนพื้นฐานได้ และรู้ว่าใช้เมื่อไร

**ลงลึก:** แปลงระบบของรอบ 2–3 ทั้งหมดเป็นโค้ด รวมถึงของที่สร้างด้วยมือไว้แล้ว

## รอบ 5: Kubernetes แกนหลัก ✅ เสร็จแล้ว

เริ่มอ่านที่ [บท 8](lessons/08-kubernetes.md) lab อยู่ใน [`labs/k8s`](labs/k8s/README.md) รวม Kustomize และ Helm จากรอบ 6 มาด้วย

1. **สถาปัตยกรรม:** เกิดอะไรขึ้นหลัง `kubectl apply` ตั้งแต่ต้นจนจบ
2. **Workload:** Pod, Deployment, StatefulSet, DaemonSet, Job
3. **Network:** Service, DNS, Gateway API, NetworkPolicy
4. **Config และ storage:** ConfigMap, Secret, PV, PVC, StorageClass
5. **Scheduling และ autoscaling:** requests, limits, affinity, taint, HPA, PodDisruptionBudget
6. **ความปลอดภัย:** RBAC, ServiceAccount, Pod Security
7. **ไล่ปัญหา:** 12 อาการ พร้อม manifest ที่พังให้ฝึกซ่อม

**ลงลึก:** ชุดโจทย์จับเวลาแบบลงมือทำ อิงหัวข้อข้อสอบ CKA

## รอบ 6: Kubernetes บน AWS และ GitOps ✅ เสร็จแล้ว

ส่วน GitOps เริ่มอ่านที่ [บท 9](lessons/09-gitops.md) lab อยู่ใน [`labs/gitops`](labs/gitops/README.md)

ส่วน AWS อยู่ใน[บท 8 ตอน 8.12–8.16](lessons/08-kubernetes.md#บทย่อย) เพราะต่อจาก Kubernetes โดยตรงและบท 9 ไม่ต้องใช้ lab อยู่ใน [`labs/eks`](labs/eks/README.md)

1. ✅ **ECR:** เก็บ image, lifecycle, สแกน
2. ✅ **ECS/Fargate เทียบ EKS:** เลือกอย่างไร พร้อมเทียบค่าใช้จ่าย
3. ✅ **EKS:** node group, Auto Mode, สิทธิ์ของ Pod, load balancer, storage
4. ✅ **GitOps ด้วย Argo CD:** deploy, rollback, database, หลายทีม, secret, canary, ไล่ปัญหา, กู้ cluster

**ลงลึก:** ทำทุกอย่างบน kind ในเครื่องก่อน แล้วขึ้น EKS จริงครั้งเดียวและลบภายในวันนั้น **ขั้นนี้รอคุณทำในบัญชีของตัวเอง** ตามตอน 8.16

## รอบ 7: Security, monitoring และ SRE บน AWS

ส่วน Observability เริ่มอ่านที่ [บท 10](lessons/10-observability-sre.md) lab อยู่ใน [`labs/observability`](labs/observability/README.md) เหลือข้อ 1, 3, 4 และ 5

1. **CloudWatch:** metric, log, alarm, dashboard, Logs Insights
2. ✅ **Prometheus, Grafana, Loki, Tempo และ OpenTelemetry:** golden signals, SLO, burn rate alert, บน Kubernetes, โจทย์พัง 10 ข้อ
3. **ตรวจสอบย้อนหลัง:** CloudTrail, Config, GuardDuty, Security Hub
4. **ข้อมูลลับและการเข้ารหัส:** KMS, Secrets Manager, Parameter Store
5. **หลายบัญชี:** Organizations, IAM Identity Center, SCP
6. ✅ **Incident:** runbook, บทบาทตอนเกิดเหตุ, postmortem

**ลงลึก:** จำลอง access key หลุด แล้วไล่ตั้งแต่ตรวจพบ ยกเลิก จนถึงสรุปความเสียหาย

## รอบ 8: Migration, DR, ค่าใช้จ่าย และ serverless

1. **Migration:** [7 Rs](https://docs.aws.amazon.com/prescriptive-guidance/latest/large-migration-guide/migration-strategies.html) (retire, retain, rehost, relocate, repurchase, replatform, refactor), สำรวจระบบ, วางแผนสลับระบบ, ย้าย database
2. **DR:** RTO, RPO และ [4 รูปแบบ](https://docs.aws.amazon.com/whitepapers/latest/disaster-recovery-workloads-on-aws/disaster-recovery-options-in-the-cloud.html) ตั้งแต่ backup and restore ถึง active/active
3. **ค่าใช้จ่าย:** อ่านบิล, tag, เลือกขนาด, Savings Plans เทียบ Spot
4. **Serverless และ queue:** Lambda, API Gateway, SQS, SNS, EventBridge

**ลงลึก:** ย้าย `demo` จาก Docker Compose ไป AWS โดยหยุดระบบให้น้อยที่สุด แล้วซ้อมลบ database และกู้คืนแบบจับเวลา

## รอบ 9: E2E DevOps project

```mermaid
flowchart LR
  A[Pull request] --> B[CI: test, scan, build] --> C[(ECR)]
  C --> D[Git config repo] --> E[Argo CD] --> F[EKS]
  T[Terraform] --> F
  T --> G[VPC, RDS, Route 53]
  F --> H[Metrics, logs, alerts]
```

ทำเป็น 6 ช่วง แต่ละช่วงจบแล้วใช้งานได้: ออกแบบ → infrastructure → CI → CD → monitoring และความปลอดภัย → ซ้อมเหตุขัดข้อง

มี **ทางเลือกแบบประหยัด** ที่ใช้ kind หรือ EC2 เครื่องเดียวแทน EKS ผลงานครบเหมือนกัน พร้อมเอกสารประกอบ portfolio และวิธีเล่าโปรเจกต์ใน 3 นาที

## รอบ 10: เตรียมสัมภาษณ์

1. **คำถามเทคนิค AWS** แยกตามบริการ พร้อมแนวตอบ และคำถามต่อที่มักตามมา
2. **สถานการณ์จริง** เช่น เว็บช้าช่วงโปรโมชัน, บิลพุ่ง 3 เท่า, deploy แล้วพังครึ่งระบบ
3. **ไล่ปัญหาสด** ชุดระบบที่พังให้แก้แบบจับเวลา
4. **ออกแบบระบบ** โครงการตอบ และโจทย์ 5 ข้อ
5. **เชิงพฤติกรรม** เล่าแบบ STAR และตอบว่าทำไมย้ายสาย
6. **คำตอบภาษาอังกฤษ** สำหรับคำถามที่พบบ่อย

รอบ 1–9 จะมีคำถามสัมภาษณ์ 10–15 ข้อท้ายรอบ รอบนี้จึงเป็นการรวบรวมและซ้อม ไม่ใช่เริ่มใหม่

---

## ทุกรอบจะได้อะไร

- บทย่อยที่อธิบายทีละส่วน และศัพท์ใหม่ใน [GLOSSARY.md](GLOSSARY.md)
- ไฟล์ lab ที่ใช้งานได้ใน `labs/`
- โจทย์ "ทำให้พัง" พร้อมเฉลย
- คำถามสัมภาษณ์ท้ายรอบ
- ค่าใช้จ่ายโดยประมาณ และขั้นตอนลบทรัพยากรก่อนเลิกเรียน
- บันทึกใน [RESOURCES.md](RESOURCES.md) ว่าอะไรทดสอบแล้ว อะไรยัง
- ตารางเรียนใน [README](README.md) ที่ปรับตามเนื้อหาใหม่

### ผมทดสอบ lab ได้แค่ไหน

| เนื้อหา | วิธีทดสอบ | ข้อจำกัด |
|---|---|---|
| Terraform, IAM, VPC, S3 | รันกับ AWS จำลอง (moto) ทั้งในเครื่องและบน GitHub Actions ผ่านแล้ว สร้างและลบระบบ 30 ชิ้นครบทั้ง dev และ prod | ไม่ได้พิสูจน์ว่า network หรือสิทธิ์ทำงานจริง และไม่เห็นค่าใช้จ่าย |
| Kubernetes, Helm | รัน kind ทั้งในเครื่องและบน GitHub Actions ผ่านแล้ว | ไม่มี load balancer และ disk ของ cloud จริง |
| Argo CD, Argo Rollouts, Sealed Secrets, External Secrets | รันบน kind ทั้งในเครื่องและบน GitHub Actions ผ่านแล้ว | ไม่มี SSO, TLS, HA และหลาย cluster ส่วน Secrets Manager เป็นตัวจำลอง |
| Prometheus, Grafana, Loki, Tempo, Alertmanager, OpenTelemetry | รันด้วย Compose ทั้งในเครื่องและบน GitHub Actions ผ่านแล้ว ส่วน kube-prometheus-stack รันบน GitHub Actions | ไม่ได้ส่งถึง PagerDuty หรือ Slack จริง ไม่มี HA และการเก็บระยะยาว |
| Jenkins | รันทั้งชุดบน GitHub Actions ผ่านแล้ว | ไม่ได้ทดสอบ webhook และ multibranch |
| EKS, ECS, ECR | Terraform รันกับ AWS จำลอง, manifest กับ token รันบน kind ทั้งหมดผ่านบน GitHub Actions | AWS จำลองไม่มี access entry กับ Pod Identity และไม่เปิด cluster จริง **คุณต้องลองในบัญชีตัวเอง** |
| CloudFront, GuardDuty | ตรวจจากเอกสารและไวยากรณ์ | **คุณต้องลองในบัญชีตัวเอง** |

## ค่าใช้จ่าย AWS ที่ต้องระวัง

ราคาตัวอย่างจากหน้า AWS ต่างกันตาม Region ให้ตรวจก่อนใช้

| บริการ | ต่อชั่วโมง | ถ้าลืมไว้ 1 เดือน (730 ชม.) |
|---|---|---|
| [EKS cluster](https://aws.amazon.com/eks/pricing/) (ยังไม่รวมเครื่อง) | $0.10 | ประมาณ $73 |
| [NAT Gateway](https://aws.amazon.com/vpc/pricing/) (ยังไม่รวมค่าข้อมูล) | $0.045 | ประมาณ $33 |
| [Public IPv4](https://aws.amazon.com/vpc/pricing/) ต่อหนึ่ง IP | $0.005 | ประมาณ $4 |

บัญชีใหม่ได้เครดิตสูงสุด $200 และ Free plan อยู่ได้ไม่เกิน 6 เดือน **จึงควรเปิดบัญชีเมื่อพร้อมเริ่มบท 6 จริง ๆ** และตรวจก่อนว่า Free plan ใช้บริการที่ต้องการได้ เพราะเปิดให้ใช้เพียงบางบริการ
