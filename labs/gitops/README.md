# Lab GitOps

Git server, Argo CD และของเสริม บน cluster จาก [lab Kubernetes](../k8s/README.md) ใช้กับ[บทที่ 9](../../lessons/09-gitops.md) ไม่มีค่าใช้จ่าย

**ต้องมี:** ทุกอย่างของ lab Kubernetes, [argocd CLI](https://argo-cd.readthedocs.io/en/stable/cli_installation/) และ memory ว่างราว 6 GB ส่วน [kubeseal](https://github.com/bitnami-labs/sealed-secrets#installation) ใช้เฉพาะตอน 9.7 และ [kubectl-argo-rollouts](https://argo-rollouts.readthedocs.io/en/stable/installation/#kubectl-plugin-installation) เฉพาะตอน 9.8

```bash
./up.sh
source env.sh     # ทำใน terminal ใหม่ทุกครั้ง
argocd app list
```

`up.sh` สร้าง cluster, เปิด Git server ที่ <http://localhost:3000> (ผู้ใช้ `dev` รหัส `devops-lab-only`), ติดตั้ง Argo CD และ login ให้ รันซ้ำได้

**repo สองที่ อย่าสับสน:** โฟลเดอร์นี้คือตัวอย่าง ส่วน repo ที่ Argo CD อ่านคือ `dev/config` บน Git server มีสำเนาอยู่ที่ `work/config` แก้ตรงนั้นแล้ว `git push`

| ไฟล์ | ทำอะไร | ตอน |
|---|---|---|
| `up.sh`, `git-server.sh`, `seed.sh` | สร้าง lab และ repo config | 9.1 |
| `argocd/` | การติดตั้ง Argo CD ด้วย Kustomize | 9.1, 9.10 |
| `config/` | เนื้อหาเริ่มต้นของ repo config (รวมกับ `../k8s/kustomize`) | 9.1, 9.5 |
| `git-server.sh webhook` | แจ้ง Argo CD ทันทีที่ push | 9.2 |
| `release.sh` | ทำหน้าที่แทน CI ของแอป | 9.3 |
| `check.sh`, `ci/config-repo.yml` | ตรวจ repo config ก่อน merge | 9.3 |
| `orders-steps/` | เปลี่ยน database ทีละขั้นและนับความผิดพลาด | 9.5 |
| `root.yaml`, `platform/` | app-of-apps, ApplicationSet, AppProject | 9.6 |
| `addons.sh sealed` / `eso`, `eso/` | จัดการ secret | 9.7 |
| `addons.sh rollouts`, `rollouts/`, `monitoring/`, `flaky/` | canary และ blue-green | 9.8 |
| `drills/` | [โจทย์ซ่อม 10 ข้อ](drills/README.md) | 9.9 |
| `test.sh` | ตรวจทุกอย่างข้างบน CI ใช้ตัวนี้ | |

## ตรวจทั้งหมดเอง

```bash
./test.sh sync        # drift, selfHeal, webhook, revert
./test.sh release     # PR ไป prod
./test.sh migrate     # เปลี่ยน database แบบพังและแบบไม่พัง
./test.sh platform    # app-of-apps และขอบเขตของ project
./test.sh secrets     # Sealed Secrets, External Secrets
./test.sh rollout     # canary, blue-green
./drills/all.sh       # โจทย์ทั้ง 10 ข้อ
```

แต่ละชุดควรเริ่มจาก lab ใหม่ บน GitHub จึงแยกเครื่องกัน

## ลบ

```bash
kind delete cluster --name lab
```

```bash
./git-server.sh stop     # ลบ repo config บน Git server ด้วย
```

```bash
rm -rf work              # สำเนาในเครื่อง ลบเมื่อไม่ต้องการงานในนั้นแล้ว
```

## เปิดไม่ขึ้น

| อาการ | ลอง |
|---|---|
| `argocd` ตอบว่าต่อ server ไม่ได้ | ยังไม่ได้ `source env.sh` ใน terminal นี้ |
| `port is already allocated` ที่ 3000 | มีโปรแกรมอื่นใช้อยู่ ปิดก่อนแล้วรัน `up.sh` ซ้ำ |
| push แล้ว `rejected` | `release.sh` หรือ `drill.sh` push แซงไปแล้ว `git pull --rebase` ก่อน |
| ลบ Git server แล้วเปิดใหม่ push ไม่ได้ | `work/config` เป็นของ repo เก่า ลบแล้วรัน `./seed.sh` |
| Application ขึ้น `connection refused` | container `gitea` ไม่ได้เปิด รัน `./git-server.sh start` |

> รหัสผ่านทั้งหมดในโฟลเดอร์นี้เป็นของ lab ที่เข้าได้จากเครื่องตัวเองเท่านั้น
