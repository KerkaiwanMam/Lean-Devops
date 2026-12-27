# แหล่งอ้างอิง

## วิธีเลือกและข้อจำกัด

ใช้เอกสารของผู้พัฒนาเครื่องมือ องค์กรมาตรฐาน และงานวิจัยเป็นหลัก ไม่ใช้บล็อกเป็นหลักฐานเดียว

**ข้อจำกัดของรอบนี้ (27 ธันวาคม 2026):** เครื่องที่ใช้จัดทำเปิดเว็บเหล่านี้โดยตรงไม่ได้ ข้อเท็จจริงจึงตรวจจากผลค้นหาที่จำกัดเฉพาะโดเมนทางการ ไม่ได้อ่านหน้าเต็มทุกหน้า ตัวเลขที่เปลี่ยนได้ เช่น ข้อสอบ ราคา และเวอร์ชัน ให้เปิดหน้าจริงยืนยันก่อนใช้ตัดสินใจ

สิ่งที่ **ไม่ได้** มาจากแหล่งอ้างอิง: ระยะเวลาในตารางเรียน, การออกแบบ lab, คำแนะนำที่ไม่มีลิงก์กำกับ และรายการที่ทำเครื่องหมาย † ซึ่งแนะนำจากความรู้ทั่วไป ยังไม่ได้ตรวจในรอบนี้

**ตัวอย่างโค้ดที่ทดสอบแล้ว**

| ตัวอย่าง | การทดสอบ |
|---|---|
| Shell script (บท 1) | รันจริง และผ่าน ShellCheck |
| Dockerfile (บท 4) | build และรันจริง ตอบ `/healthz` ได้ และไม่รันเป็น root |
| GitHub Actions (บท 5) | ผ่าน actionlint แต่ยังไม่ได้รันบน GitHub |
| Terraform backend (บท 7) | ผ่าน `fmt` และ `validate` ด้วย Terraform 1.17.3 แต่ไม่ได้ต่อ S3 จริง |
| Kubernetes manifest (บท 8) | API server v1.34 รับแบบ server-side dry run แต่ยังไม่ได้รัน Pod จริง |
| systemd unit, PromQL (บท 1, 10) | ยังไม่ได้รัน |

## ภาพรวมและงานวิจัย

- [DORA metrics](https://dora.dev/guides/dora-metrics/) · [ประวัติของตัวชี้วัด](https://dora.dev/insights/dora-metrics-history/) · [Capabilities](https://dora.dev/capabilities/)
- [รายงาน DORA 2025](https://dora.dev/dora-report-2025/)
- [CNCF Annual Survey 2025](https://www.cncf.io/announcements/2026/01/20/kubernetes-established-as-the-de-facto-operating-system-for-ai-as-production-use-hits-82-in-2025-cncf-annual-cloud-native-survey/) (เผยแพร่มกราคม 2026)
- [roadmap.sh DevOps](https://roadmap.sh/devops) · [ลำดับการเรียน](https://roadmap.sh/devops/how-to-become-devops-engineer) (ชุมชนจัดทำ ใช้ดูภาพรวม)
- [The Twelve-Factor App](https://12factor.net/)

## พื้นฐาน

- [MIT Missing Semester 2026](https://missing.csail.mit.edu/2026/)
- [The Linux Command Line](https://linuxcommand.org/tlcl.php) (PDF ฟรี)
- [Pro Git](https://git-scm.com/book/en/v2) (ฟรี)
- [Python Tutorial](https://docs.python.org/3/tutorial/) †
- [Cloudflare Learning Center](https://www.cloudflare.com/learning/) † · [MDN HTTP](https://developer.mozilla.org/en-US/docs/Web/HTTP) † · [Let's Encrypt](https://letsencrypt.org/docs/) †

## Container, CI/CD และ GitOps

- [Docker: Building best practices](https://docs.docker.com/build/building/best-practices/) · [Lab](https://docs.docker.com/guides/lab-building-images/)
- [GitHub Actions: Secure use](https://docs.github.com/en/actions/reference/security/secure-use) · [OIDC](https://docs.github.com/en/actions/concepts/security/openid-connect) · [Artifact attestations](https://docs.github.com/en/actions/concepts/security/artifact-attestations)
- [OpenGitOps](https://opengitops.dev/) · [Argo CD: Automated sync](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/) · [Argo Rollouts](https://argo-rollouts.readthedocs.io/en/stable/concepts/)

## Cloud และ IaC

- [AWS Well-Architected: IAM](https://docs.aws.amazon.com/wellarchitected/latest/framework/sec-iam.html) · [Free Tier FAQ](https://aws.amazon.com/free/free-tier-faqs/)
- [Terraform: State](https://developer.hashicorp.com/terraform/language/state) · [ข้อมูลลับ](https://developer.hashicorp.com/terraform/language/manage-sensitive-data) · [S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3)
- [OpenTofu: State encryption](https://opentofu.org/docs/language/state/encryption/)
- [Ansible: Playbooks](https://docs.ansible.com/projects/ansible/latest/playbook_guide/playbooks_intro.html)

## Kubernetes

- [Learn Kubernetes Basics](https://kubernetes.io/docs/tutorials/kubernetes-basics/) · [Probes](https://kubernetes.io/docs/concepts/workloads/pods/probes/) · [kind](https://kind.sigs.k8s.io/docs/user/quick-start/)
- [RBAC good practices](https://kubernetes.io/docs/concepts/security/rbac-good-practices/) · [Secrets good practices](https://kubernetes.io/docs/concepts/security/secrets-good-practices/) · [Security checklist](https://kubernetes.io/docs/concepts/security/security-checklist/)
- [Ingress NGINX retirement](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/)

## Observability และ SRE

- [Google SRE Book](https://sre.google/sre-book/table-of-contents/) · [SRE Workbook](https://sre.google/workbook/table-of-contents/)
- [Prometheus: Alerting](https://prometheus.io/docs/practices/alerting/) · [OpenTelemetry](https://opentelemetry.io/docs/)

## ความปลอดภัย

- [OWASP Top 10 CI/CD Security Risks](https://owasp.org/www-project-top-10-ci-cd-security-risks/) · [SLSA v1.2](https://slsa.dev/spec/v1.2/build-track-basics) · [Sigstore](https://docs.sigstore.dev/cosign/verifying/verify/)
- [NIST SP 800-204D](https://nvlpubs.nist.gov/nistpubs/SpecialPublications/NIST.SP.800-204D.pdf)
- [Trivy advisory GHSA-69fq-xp46-6x23](https://github.com/aquasecurity/trivy/security/advisories/GHSA-69fq-xp46-6x23)

## ใบรับรอง

- [CKA](https://www.cncf.io/training/certification/cka/) · [Terraform Associate 004](https://developer.hashicorp.com/terraform/tutorials/certification-004/associate-review-004) · [AWS DOP-C02](https://docs.aws.amazon.com/aws-certification/latest/devops-engineer-professional-02/devops-engineer-professional-02.html)

## ตลาดงาน

เว็บหางานและบริษัทเอกชน ใช้ดูแนวโน้มเท่านั้น

- [InterviewStack](https://interviewstack.io/blog/devops-engineer-skills-companies-want-2026) · [Owlapply](https://owlapply.com/en/careers/devops-engineer) · [Career.now](https://career.now/resume-keywords/devops-engineer)
- [JobsDB: DevOps Engineer](https://th.jobsdb.com/devops-engineer-jobs)
