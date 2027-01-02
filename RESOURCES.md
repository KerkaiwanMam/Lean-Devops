# แหล่งอ้างอิง

## วิธีเลือกและข้อจำกัด

ใช้เอกสารของผู้พัฒนาเครื่องมือ องค์กรมาตรฐาน และงานวิจัยเป็นหลัก ไม่ใช้บล็อกเป็นหลักฐานเดียว

**ข้อจำกัดของรอบนี้ (27 ธันวาคม 2026):** เครื่องที่ใช้จัดทำเปิดเว็บเหล่านี้โดยตรงไม่ได้ ข้อเท็จจริงจึงตรวจจากผลค้นหาที่จำกัดเฉพาะโดเมนทางการ ไม่ได้อ่านหน้าเต็มทุกหน้า ตัวเลขที่เปลี่ยนได้ เช่น ข้อสอบ ราคา และเวอร์ชัน ให้เปิดหน้าจริงยืนยันก่อนใช้ตัดสินใจ

สิ่งที่ **ไม่ได้** มาจากแหล่งอ้างอิง: ระยะเวลาในตารางเรียน, การออกแบบ lab, คำแนะนำที่ไม่มีลิงก์กำกับ และรายการที่ทำเครื่องหมาย † ซึ่งแนะนำจากความรู้ทั่วไป ยังไม่ได้ตรวจในรอบนี้

**ตัวอย่างโค้ดที่ทดสอบแล้ว**

| ตัวอย่าง | การทดสอบ |
|---|---|
| Shell script (บท 1) | รันจริง และผ่าน ShellCheck |
| แอป `labs/demo` | unit test 9 ข้อผ่าน, เปิดพร้อม Redis, smoke test ผ่าน, ข้อมูลอยู่ครบหลังลบ container |
| คู่มือ GitHub Actions (บท 5.1–5.5, 5.7, 5.8) | ผลลัพธ์และเวลาที่แสดงมาจาก `demo-ci`, `actions-lab` และโจทย์ซ่อม 6 ข้อ ที่รันบน GitHub จริงเมื่อ 1 มกราคม 2027 (บางบรรทัดตัดให้สั้น) **ยังไม่ได้รัน:** ruleset, merge queue, composite action, `gh actions-lock`, Dependabot, OIDC, การ push เข้า GHCR |
| Deploy ผ่าน SSH (บท 5.6) | `cd-lab` รันบน GitHub กับ server จำลอง: ขึ้นเวอร์ชันใหม่, ย้อนกลับเมื่อพัง, tag ที่ไม่มี, key ที่สั่งอย่างอื่นไม่ได้ **ยังไม่ได้รัน:** server จริง, การอนุมัติผ่าน environment, workflow `rollback` |
| `release.yml` (บท 5.5, 5.6) | ผ่าน actionlint ขั้น build, ทดสอบ และ deploy ผ่าน SSH รันจริงแล้วใน workflow อื่น ส่วน push เข้า GHCR ยังไม่ได้รัน |
| GitLab CI (บท 5.9) | job `lint` และ `test` รันด้วย `gitlab-ci-local` ในเครื่อง ยังไม่ได้รันบน GitLab จริง |
| Jenkins (บท 5.10–5.12) | รันบน GitHub จริง: pipeline ของ `demo`, job `features`, งานค้างในคิว, สำรองและกู้คืน **ยังไม่ได้รัน:** webhook, poll SCM, Multibranch, การอัปเดตข้ามเวอร์ชัน |
| โจทย์ container พัง 6 ข้อ | รันจริงทั้งแบบพังและแบบเฉลย มี CI ตรวจ |
| ตัวอย่าง Go และ Node (บท 4.6) | build และรันแบบจำกัดสิทธิ์ผ่านบน GitHub จริง เวลาและขนาดของ Go วัดในเครื่องทดสอบ |
| คู่มือ Docker (บท 4.1–4.10) | ผลลัพธ์ เวลา และขนาดที่แสดงมาจากการรันจริงด้วย Docker 29.10.2 และ Compose 5.8.1 บน Linux เมื่อ 1 มกราคม 2027 (บางบรรทัดตัดให้สั้น) **ยังไม่ได้รัน:** เว็บ static, cache บน registry, Docker Desktop, SELinux, ufw, rootless, `live-restore`, การ reboot จริง และการเปลี่ยนช่วง IP ใน `daemon.json` |
| Git 5 โจทย์ (บท 3) | สร้าง repo แล้วแก้ครบทุกข้อ |
| `labs/aws`: `up.sh`, `down.sh`, `fault.sh` (บท 6) | รันครบกับ AWS จำลอง (moto): สร้าง พัง 8 แบบ ซ่อมกลับเหมือนเดิม และลบไม่เหลือ **ไม่ได้พิสูจน์ network, สิทธิ์, Session Manager หรือค่าใช้จ่ายจริง** |
| `user-data.sh` (บท 6.4) | รันผ่านใน container ของ Amazon Linux 2023 บน GitHub: ติดตั้ง Docker, build และแอปตอบ ยังไม่ได้รันผ่าน cloud-init บน EC2 จริง |
| `labs/ha` 5 การทดลอง (บท 6.9) | รันจริงในเครื่องและบน GitHub ตัวเลขในบทมาจากผลจริง ใช้ HAProxy แทน ALB |
| `labs/database` (บท 6.8) | รันจริงในเครื่องและบน GitHub: กู้จาก dump ได้ 1000 แถว กู้ย้อนเวลาได้ 1500 แถว |
| `labs/aws/ha`, `labs/aws/s3` (บท 6.6, 6.10) | สร้างและลบครบกับ AWS จำลอง ส่วน instance refresh จำลองไม่ได้ ตรวจแค่รูปแบบคำสั่ง **เวลาที่ใช้ การขยายตามโหลด และค่าใช้จ่ายยังไม่ได้วัดใน AWS จริง** |
| คำสั่ง RDS และ snapshot (บท 6.7, 6.8) | คำสั่งสร้าง กู้ และลบ ผ่านกับ AWS จำลอง การ mount snapshot, EFS และ CloudFront (6.11) ยังไม่ได้รัน |
| IAM quiz 15 ข้อ (บท 6.2) | เฉลย 13 ข้อตรงกับตัวประเมินของ moto อีก 2 ข้อที่มีเงื่อนไข Region ตรวจจากเอกสาร ยังไม่ได้ถาม AWS จริง รัน `quiz.sh --check` เพื่อเทียบได้ |
| OIDC กับ GitHub, `aws login`, ขยาย disk, อาการในตาราง 8 สาเหตุ (บท 6) | มาจากเอกสารและหลักการ network ยังไม่ได้รันใน AWS จริง ยกเว้นข้อ 6 ที่ลองใน container |
| Terraform (บท 7.1–7.8) | รันจริงด้วย Terraform 1.17.3, AWS provider 6.75.0 กับ AWS จำลอง (moto 5.2.7) ในเครื่องและบน GitHub: สร้างและลบ dev กับ prod, lock, กู้ state, import, drift และโจทย์ซ่อม 10 ข้อ module ผ่าน test ด้วย OpenTofu 1.13.14 ด้วย **ยังไม่ได้รัน:** บัญชี AWS จริง, instance refresh และ pipeline ตัวอย่างที่ใช้ OIDC |
| CloudFormation (บท 7.9) | สร้าง แก้ และลบ กับ AWS จำลอง ส่วน rollback, รายละเอียด change set และ drift มาจากเอกสาร |
| Ansible (บท 7.10) | รันจริงกับ Ubuntu 24.04 สองเครื่องใน Docker ในเครื่องและบน GitHub ยังไม่ได้รันกับ EC2 |
| Kubernetes (บท 8) | รันจริงด้วย kind v1.37 ทั้ง 3 เครื่อง เมื่อ 1 มกราคม 2027 บน GitHub มี 6 ชุด: อัปเดตระหว่างมี traffic, NetworkPolicy กับ Gateway, HPA, Kustomize กับ Helm, กู้ etcd และโจทย์ซ่อม 12 ข้อ **ยังไม่ได้รัน:** load balancer และ disk ของ cloud, HTTPS ที่ Gateway, encryption at rest, `kubeadm upgrade`, Cluster Autoscaler |
| EKS, ECR, ECS (บท 8.12–8.16) | Terraform สร้างและลบครบกับ AWS จำลอง (moto 5.2.7) และผ่าน `terraform test` · token, trust policy, PVC และ Ingress ที่ค้าง รันจริงบน kind · ราคาดึงจากรายการราคาของ AWS เมื่อ 2 มกราคม 2027 **ยังไม่ได้รันบน AWS จริงเลย:** cluster, access entry, Pod Identity, ALB, EBS, push และสแกนใน ECR, `up.sh` กับ `down.sh` |
| GitOps (บท 9) | รันจริงบน kind เมื่อ 1 มกราคม 2027 ด้วย Argo CD 3.6.7, Argo Rollouts 1.11.0, Sealed Secrets 0.41.2, External Secrets 3.0.0 บน GitHub มี 7 ชุดที่ใช้ image ทางการ: sync, PR ไป prod, เปลี่ยน database, ขอบเขตของ project, secret, canary กับ blue-green และโจทย์ซ่อม 10 ข้อ ตัวเลขเวลาในบทวัดในเครื่องทดสอบ ซึ่งใช้ Argo CD, Rollouts และ External Secrets ที่ build จากโค้ดทางการรุ่นเดียวกัน **รันในเครื่องเท่านั้น:** กู้ทั้ง cluster, กุญแจ Sealed Secrets หาย, policy ของ RBAC **ยังไม่ได้รัน:** SSO, TLS, HA, อัปเกรด, หลาย cluster, การแจ้งเตือน, Secrets Manager จริง, traffic routing, workflow ตัวอย่าง `ci/config-repo.yml` |
| Observability (บท 10) | รันจริงเมื่อ 2 มกราคม 2027 ด้วย Prometheus 3.17.0, Alertmanager 0.35.1, Grafana 13.4.1, Loki 3.7.11, Tempo 3.1.2 และ OpenTelemetry Collector 0.167.0 บน GitHub มี 6 ชุด: unit test ของ alert, สัญญาณครบสามแบบ, ข้อความถึงเวร, โจทย์พัง 10 ข้อ และ kube-prometheus-stack 97.3.1 บน kind ตัวเลขเวลาและโหลดวัดในเครื่องทดสอบ **รันบน GitHub เท่านั้น:** ส่วน Kubernetes (ตอน 10.9) **ยังไม่ได้รัน:** ส่งถึง PagerDuty หรือ Slack จริง, dead man's switch ภายนอก, HA, การเก็บระยะยาว (Thanos, Mimir), Loki และ Tempo บน Kubernetes, CloudWatch, zero-code instrumentation |
| systemd unit (บท 1) | ยังไม่ได้รัน |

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

- Git: [Git Objects](https://git-scm.com/book/en/v2/Git-Internals-Git-Objects) · [Reset Demystified](https://git-scm.com/book/en/v2/Git-Tools-Reset-Demystified) · [Rebasing](https://git-scm.com/book/en/v2/Git-Branching-Rebasing) · [GitHub: Removing sensitive data](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository) · [DORA: Trunk-based development](https://dora.dev/capabilities/trunk-based-development/)
- Docker: [Dockerfile reference](https://docs.docker.com/reference/dockerfile/) · [Security](https://docs.docker.com/engine/security/) · [Volumes](https://docs.docker.com/engine/storage/volumes/) · [Resource constraints](https://docs.docker.com/engine/containers/resource_constraints/) · [Restart policies](https://docs.docker.com/engine/containers/start-containers-automatically/) · [Compose ตัวแปร](https://docs.docker.com/compose/how-tos/environment-variables/envvars-precedence/)
- Docker เชิงลึก: [Storage drivers](https://docs.docker.com/engine/storage/drivers/select-storage-driver/) · [Bridge network](https://docs.docker.com/engine/network/drivers/bridge/) · [Cache](https://docs.docker.com/build/cache/optimize/) · [Multi-platform](https://docs.docker.com/build/building/multi-platform/) · [Logging](https://docs.docker.com/engine/logging/configure/) · [Merge Compose files](https://docs.docker.com/reference/compose-file/merge/)
- Jenkins: [ติดตั้งด้วย Docker](https://www.jenkins.io/doc/book/installing/docker/) · [Controller isolation](https://www.jenkins.io/doc/book/security/controller-isolation/) · [Using a Jenkinsfile](https://www.jenkins.io/doc/book/pipeline/jenkinsfile/) · [Shared libraries](https://www.jenkins.io/doc/book/pipeline/shared-libraries/) · [Configuration as Code](https://www.jenkins.io/doc/book/managing/casc/) · [Backup](https://www.jenkins.io/doc/book/system-administration/backing-up/)
- Docker: [Port publishing](https://docs.docker.com/engine/network/port-publishing/) · [Volume และ bind mount](https://docs.docker.com/learn/content/keep-data-with-volumes-and-bind-mounts/) · [Compose startup order](https://docs.docker.com/compose/how-tos/startup-order/) · [Build secrets](https://docs.docker.com/build/building/secrets/)
- GitHub Actions: [Workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax) · [Events](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows) · [Contexts](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts) · [Required checks](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks) · [Lockfile](https://docs.github.com/en/actions/concepts/security/workflow-dependency-lockfiles) · [pull_request_target](https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target)
- GitHub: [Container registry](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry) · [Environments](https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments) · [Dependency caching](https://docs.github.com/en/actions/concepts/workflows-and-actions/dependency-caching)
- [GitLab: CI/CD YAML](https://docs.gitlab.com/ci/yaml/) · [Variables](https://docs.gitlab.com/ci/variables/) · [Migrate from GitHub Actions](https://docs.gitlab.com/ci/migration/github_actions/) · [Jenkins: Pipeline syntax](https://www.jenkins.io/doc/book/pipeline/syntax/)
- [Docker: Building best practices](https://docs.docker.com/build/building/best-practices/) · [Lab ของ Docker](https://docs.docker.com/guides/?tags=labs)
- [GitHub Actions: Secure use](https://docs.github.com/en/actions/reference/security/secure-use) · [OIDC](https://docs.github.com/en/actions/concepts/security/openid-connect) · [Artifact attestations](https://docs.github.com/en/actions/concepts/security/artifact-attestations)
- [OpenGitOps](https://opengitops.dev/) · [Argo CD: Automated sync](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/) · [Argo Rollouts](https://argo-rollouts.readthedocs.io/en/stable/concepts/)
- Argo CD: [Sync options](https://argo-cd.readthedocs.io/en/stable/user-guide/sync-options/) · [Sync waves](https://argo-cd.readthedocs.io/en/stable/user-guide/sync-waves/) · [Diffing](https://argo-cd.readthedocs.io/en/stable/user-guide/diffing/) · [Best practices](https://argo-cd.readthedocs.io/en/stable/user-guide/best_practices/) · [ApplicationSet](https://argo-cd.readthedocs.io/en/stable/operator-manual/applicationset/) · [Secret management](https://argo-cd.readthedocs.io/en/stable/operator-manual/secret-management/) · [Disaster recovery](https://argo-cd.readthedocs.io/en/stable/operator-manual/disaster_recovery/) (อ่านจากเอกสารใน repo ของ v3.6.7)
- [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets) · [External Secrets](https://external-secrets.io/latest/) · [Parallel Change](https://martinfowler.com/bliki/ParallelChange.html) † · [Flux](https://fluxcd.io/flux/get-started/) †

## Cloud และ IaC

- [AWS Well-Architected: IAM](https://docs.aws.amazon.com/wellarchitected/latest/security-pillar/identity-and-access-management.html) · [Free Tier FAQ](https://aws.amazon.com/free/free-tier-faqs/)
- AWS พื้นฐาน: [Regions](https://docs.aws.amazon.com/global-infrastructure/latest/regions/aws-regions.html) · [CLI setup](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-quickstart.html) · [Root user](https://docs.aws.amazon.com/IAM/latest/UserGuide/root-user-best-practices.html) · [Budgets FAQ](https://aws.amazon.com/aws-cost-management/aws-budgets/faqs/)
- IAM: [Policy evaluation](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html) · [Policy simulator](https://docs.aws.amazon.com/IAM/latest/UserGuide/policies_policy-simulator-how-to.html) · [GitHub OIDC ใน AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws)
- VPC: [IP addressing](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-ip-addressing.html) · [Network ACL](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-network-acls.html) · [S3 gateway endpoint](https://docs.aws.amazon.com/vpc/latest/privatelink/vpc-endpoints-s3.html) · [Regional NAT gateway](https://docs.aws.amazon.com/vpc/latest/userguide/nat-gateways-regional.html)
- EC2: [Lifecycle](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-lifecycle.html) · [Session Manager](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-prerequisites.html) · [แก้ปัญหาการเชื่อมต่อ](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/TroubleshootingInstancesConnecting.html)
- Storage: [S3 storage classes](https://docs.aws.amazon.com/AmazonS3/latest/userguide/storage-class-intro.html) · [S3 lifecycle](https://docs.aws.amazon.com/AmazonS3/latest/userguide/intro-lifecycle-rules.html) · [EBS snapshots](https://docs.aws.amazon.com/ebs/latest/userguide/how_snapshots_work.html) · [EBS Multi-AZ](https://aws.amazon.com/ebs/multi-az/) · [EFS](https://docs.aws.amazon.com/efs/latest/ug/how-it-works.html)
- Database: [RDS failover](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Concepts.MultiAZ.Failover.html) · [RDS best practices](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/CHAP_BestPractices.html) · [DynamoDB partition key](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/bp-partition-key-uniform-load.html)
- HA: [ALB troubleshooting](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/load-balancer-troubleshooting.html) · [Instance refresh](https://docs.aws.amazon.com/autoscaling/ec2/userguide/instance-refresh-overview.html) · [Target tracking](https://docs.aws.amazon.com/autoscaling/ec2/userguide/policy_creating.html)
- DNS และ CDN: [Alias เทียบ CNAME](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resource-record-sets-choosing-alias-non-alias.html) · [CloudFront OAC](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html) · [ACM](https://docs.aws.amazon.com/acm/latest/userguide/acm-certificate-characteristics.html)
- [Terraform: State](https://developer.hashicorp.com/terraform/language/state) · [ข้อมูลลับ](https://developer.hashicorp.com/terraform/language/manage-sensitive-data) · [S3 backend](https://developer.hashicorp.com/terraform/language/backend/s3)
- Terraform ลงมือ: [for_each](https://developer.hashicorp.com/terraform/language/meta-arguments/for_each) · [moved](https://developer.hashicorp.com/terraform/language/block/moved) · [Import](https://developer.hashicorp.com/terraform/language/import) · [Module composition](https://developer.hashicorp.com/terraform/language/modules/develop/composition) · [Workspaces](https://developer.hashicorp.com/terraform/cli/workspaces) · [Tests](https://developer.hashicorp.com/terraform/language/tests) · [Style guide](https://developer.hashicorp.com/terraform/language/style)
- [CloudFormation best practices](https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/best-practices.html) · [cfn-lint](https://github.com/aws-cloudformation/cfn-lint)
- [OpenTofu: State encryption](https://opentofu.org/docs/language/state/encryption/)
- [Ansible: Playbooks](https://docs.ansible.com/projects/ansible/latest/playbook_guide/playbooks_intro.html) · [Variables](https://docs.ansible.com/projects/ansible/latest/playbook_guide/playbooks_variables.html) · [Roles](https://docs.ansible.com/projects/ansible/latest/playbook_guide/playbooks_reuse_roles.html)

## Kubernetes

- [Learn Kubernetes Basics](https://kubernetes.io/docs/tutorials/kubernetes-basics/) · [Probes](https://kubernetes.io/docs/concepts/workloads/pods/probes/) · [kind](https://kind.sigs.k8s.io/docs/user/quick-start/)
- [RBAC good practices](https://kubernetes.io/docs/concepts/security/rbac-good-practices/) · [Secrets good practices](https://kubernetes.io/docs/concepts/security/secrets-good-practices/) · [Security checklist](https://kubernetes.io/docs/concepts/security/security-checklist/)
- [Ingress NGINX retirement](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/) · [Gateway API](https://gateway-api.sigs.k8s.io/) · [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
- [Pod termination](https://kubernetes.io/docs/concepts/workloads/pods/pod-termination/) · [Resource management](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/) · [HPA](https://kubernetes.io/docs/concepts/workloads/autoscaling/horizontal-pod-autoscale/) · [Disruptions](https://kubernetes.io/docs/concepts/workloads/pods/disruptions/)
- [etcd สำรองและกู้](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/) · [Version skew](https://kubernetes.io/releases/version-skew-policy/) · [Helm](https://helm.sh/docs/) · [หลักสูตร CKA ของ CNCF](https://github.com/cncf/curriculum)
- EKS: [คู่มือเลือกบริการ container](https://docs.aws.amazon.com/decision-guides/latest/decision-guides/choosing-aws-container-service.html) · [Auto Mode](https://docs.aws.amazon.com/eks/latest/userguide/automode.html) · [รุ่นของ Kubernetes](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html) · [Access entries](https://docs.aws.amazon.com/eks/latest/userguide/access-entries.html) · [Pod Identity](https://docs.aws.amazon.com/eks/latest/userguide/pod-identities.html) (อ่านจาก[ต้นฉบับบน GitHub](https://github.com/awsdocs/amazon-eks-user-guide))
- ECR: [Lifecycle policy](https://docs.aws.amazon.com/AmazonECR/latest/userguide/LifecyclePolicies.html) · [Image scanning](https://docs.aws.amazon.com/AmazonECR/latest/userguide/image-scanning.html) (ตรวจจากผลค้นหา)

## Observability และ SRE

- [Google SRE Book](https://sre.google/sre-book/table-of-contents/) · [SRE Workbook](https://sre.google/workbook/table-of-contents/)
- SRE: [Alerting on SLOs](https://sre.google/workbook/alerting-on-slos/) · [Error budget policy](https://sre.google/workbook/error-budget-policy/) · [Being on-call](https://sre.google/sre-book/being-on-call/) · [Managing incidents](https://sre.google/sre-book/managing-incidents/) · [Postmortem culture](https://sre.google/workbook/postmortem-culture/) · [Eliminating toil](https://sre.google/sre-book/eliminating-toil/)
- Prometheus: [Alerting](https://prometheus.io/docs/practices/alerting/) · [Naming](https://prometheus.io/docs/practices/naming/) · [Histograms](https://prometheus.io/docs/practices/histograms/) · [Unit testing rules](https://prometheus.io/docs/prometheus/latest/configuration/unit_testing_rules/) · [Storage](https://prometheus.io/docs/prometheus/latest/storage/) · [Alertmanager](https://prometheus.io/docs/alerting/latest/alertmanager/)
- [OpenTelemetry](https://opentelemetry.io/docs/) · [Sampling](https://opentelemetry.io/docs/concepts/sampling/) · [W3C Trace Context](https://www.w3.org/TR/trace-context/)
- Grafana: [Loki label](https://grafana.com/docs/loki/latest/get-started/labels/bp-labels/) · [LogQL](https://grafana.com/docs/loki/latest/query/) · [TraceQL](https://grafana.com/docs/tempo/latest/traceql/) · [Provisioning](https://grafana.com/docs/grafana/latest/administration/provisioning/)
- Kubernetes: [kube-prometheus-stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack) · [Prometheus Operator](https://prometheus-operator.dev/docs/developer/getting-started/)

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
