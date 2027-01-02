# 9.10 ดูแล Argo CD และกู้ทั้งระบบจาก Git

**จบตอนนี้ทำได้:** ลบ cluster แล้วสร้างกลับจาก Git พร้อมบอกได้ว่าอะไรไม่กลับมา และดูแล Argo CD ให้เป็นระบบ production

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [9.6](6-platform.md), [9.7](7-secrets.md)

## 1. ลบทั้ง cluster

ข้ออ้างใหญ่ที่สุดของ GitOps คือ "สร้างใหม่จาก Git ได้" อย่าเชื่อ ลองเลย Git server ของเราอยู่นอก cluster ด้วยเหตุผลนี้

```bash
kind delete cluster --name lab
./up.sh
kubectl apply -f root.yaml
```

```console
ครบใน 24 s
NAME        SYNC STATUS   HEALTH STATUS
orders      Synced        Healthy
root        Synced        Healthy
shop-dev    Synced        Healthy
shop-prod   Synced        Healthy
```

**คำสั่งเดียว 24 วินาที ได้ครบทั้งสี่แอป** รวมเวลาสร้าง cluster และใส่ image แล้ว 2 นาที 46 วินาทีในเครื่องของเรา

### อะไรไม่กลับมา

```console
$ kubectl -n orders logs job/migrate
รัน   001_init
รัน   002_add_name
รัน   003_copy_names
รัน   004_drop_fullname
```

migration รันใหม่ตั้งแต่ต้น แปลว่า database **ว่างเปล่า** ลูกค้า 1,271 คนหายไปแล้ว ทุกหน้าจอเขียวหมด

| | กลับมาจาก Git | ต้องกู้จากที่อื่น |
|---|---|---|
| Deployment, Service, ConfigMap | ✓ | |
| schema | ✓ จาก migration | |
| **ข้อมูลใน database และ PVC** | | backup |
| Secret | | secret manager หรือกุญแจของ Sealed Secrets ซึ่งต้องใส่**ก่อน** `root.yaml` |
| image | | registry |
| Application ที่สร้างด้วยมือ | | ไม่มีที่ไหนเก็บ |

**GitOps กู้โครงสร้าง ไม่ได้กู้ข้อมูล** แผนกู้ระบบต้องมีสองส่วนเสมอ

## 2. ใครดูแล Argo CD

[`argocd/`](../../labs/gitops/argocd/kustomization.yaml) ของเราเป็น Kustomize ที่ชี้เวอร์ชันชัดเจนแล้วแก้เฉพาะที่ต่าง ทำแบบนี้แล้ว Argo CD ดูแลตัวเองได้ด้วย Application อีกตัวที่ชี้มาที่โฟลเดอร์นี้ ข้อดีคืออัปเกรดผ่าน PR ข้อเสียคือถ้าตั้งค่าผิดจนมันล่ม มันแก้ตัวเองไม่ได้ ต้องมีขั้นตอน `kubectl apply -k` ด้วยมือเขียนไว้

ตอนติดตั้งต้องใช้ `--server-side --force-conflicts` เพราะ CRD บางตัวใหญ่เกินกว่า apply แบบปกติจะเก็บได้

## 3. อัปเกรด

1. อ่าน [upgrading guide](https://argo-cd.readthedocs.io/en/stable/operator-manual/upgrading/overview/) **ทุกรุ่นย่อยที่ข้าม** จาก 3.4 ไป 3.6 ต้องอ่านสองหน้า
2. สำรอง
3. ลองใน cluster ทดลองที่ชี้ repo เดียวกัน ดูว่ามีแอปไหนกลายเป็น `OutOfSync`
4. แก้เลขเวอร์ชันหนึ่งบรรทัด แล้ว apply **ทั้งชุด** ไม่ใช่เปลี่ยนแค่ image
5. อัปเดตคำสั่ง `argocd` ในเครื่องและใน CI ให้ตรงกัน

ระหว่างอัปเกรดแอปของผู้ใช้ไม่กระทบ เราลองหยุด controller แล้ว push ของใหม่: แอปเดิมรันต่อ ของใหม่ไม่ขึ้น พอเปิด controller กลับ ตามทันใน 3 วินาที นี่คือข้อดีของแบบ pull งานที่พลาดไปไม่หาย มันอ่านสภาพล่าสุดจาก Git

## 4. สำรอง

```bash
argocd admin export -n argocd > backup.yaml
```

ของเราได้ Application, ApplicationSet, AppProject, ConfigMap และ **Secret หนึ่งตัว** ไฟล์นี้จึงเป็นความลับ เก็บแบบเข้ารหัส

ถ้าทุกอย่างอยู่ใน Git แล้ว ไฟล์นี้สำคัญน้อยลงมาก เหลือแค่ผู้ใช้, token และกุญแจของ repo ลองเทียบดู ถ้าใน backup มีของที่ไม่อยู่ใน Git แปลว่ายังมีงานค้าง

## 5. ความปลอดภัย

Argo CD คือเป้าหมายที่คุ้มที่สุดในบริษัท เพราะสั่ง production ได้ทุกแอป

- [ ] **ไม่เปิดหน้าเว็บสู่อินเทอร์เน็ต** ให้เข้าผ่าน VPN หรือ zero-trust proxy
- [ ] TLS จริง ใน lab เราตั้ง `server.insecure` เพราะเข้าผ่าน `port-forward` เท่านั้น **ห้ามเอาไปใช้**
- [ ] login ด้วย SSO แล้วปิด `admin` (`admin.enabled: "false"`) ลบ Secret `argocd-initial-admin-secret`
- [ ] `policy.default` เป็นว่างหรือ `role:readonly`
- [ ] ไม่ใช้ project `default` กับแอปจริง ([9.6](6-platform.md))
- [ ] กุญแจอ่าน repo เป็นแบบอ่านอย่างเดียว ต่อ repo
- [ ] webhook มี secret
- [ ] ติดตาม[ประกาศความปลอดภัย](https://github.com/argoproj/argo-cd/security/advisories) และอัปเดตรุ่น patch เร็ว

## 6. รู้ก่อนผู้ใช้

Argo CD ไม่บอกใครเองว่า sync พัง ต้องต่อสองทาง

**Notifications** มากับตัวติดตั้ง ตั้งสามอย่าง: ส่งไปไหน (Slack, email, webhook), ข้อความแบบไหน และเมื่อไร เริ่มจาก[ชุดสำเร็จ](https://argo-cd.readthedocs.io/en/stable/operator-manual/notifications/catalog/) แล้วเลือกแค่

- `on-health-degraded`
- `on-sync-failed`
- `on-deployed` เฉพาะ prod

อย่าเปิดทุกตัวกับทุกแอป สัปดาห์ต่อมาจะไม่มีใครอ่าน

**Metrics** มีให้ Prometheus อยู่แล้ว ใช้เตือนเมื่อแอปค้าง `OutOfSync` นานเกิน 15 นาที เช่นกรณี migration พังใน[ตอน 9.5](5-database.md) ซึ่งหน้าเว็บของผู้ใช้ปกติทุกอย่าง รายละเอียดใน[บท 10](../10-observability-sre.md)

## 7. เมื่อโตขึ้น

| อาการ | ปรับ |
|---|---|
| Argo CD ล่มแล้ว deploy ไม่ได้เลย | ติดตั้งแบบ [HA](https://argo-cd.readthedocs.io/en/stable/operator-manual/high_availability/) ต้องมีอย่างน้อย 3 เครื่อง |
| render ช้า แอปหลายร้อย | เพิ่ม `repo-server` |
| controller ใช้ memory สูง หลาย cluster | แบ่ง shard |
| monorepo ใหญ่ push ทีทุกแอป refresh | annotation `manifest-generate-paths` |

อย่าเริ่มจากตรงนี้ การติดตั้งธรรมดาเพียงพอสำหรับทีมส่วนใหญ่ในช่วงแรก

## 8. ถ้าที่ทำงานใช้ Flux

| ในบทนี้ | ใน Flux |
|---|---|
| Application (Kustomize) | `GitRepository` + `Kustomization` |
| Application (Helm) | `HelmRelease` |
| app-of-apps, wave | `Kustomization` ซ้อนกัน กับ `dependsOn` |
| Image Updater | image automation controllers |
| AppProject | RBAC ของ Kubernetes ผ่าน `serviceAccountName` |
| Argo Rollouts | Flagger |
| หน้าเว็บ | ไม่มีในตัว |

หลักสี่ข้อ, โครง repo, การย้อน และ expand/contract ใช้ได้เหมือนเดิมทุกอย่าง

## 9. สิ่งที่บทนี้ยังไม่ได้ทดสอบ

อัปเกรดข้ามเวอร์ชันจริง, HA, SSO, TLS, การแจ้งเตือนไปยัง Slack จริง, หลาย cluster และ `argocd admin import` ขั้นตอนเหล่านี้อ้างจากเอกสาร ลองเองก่อนเชื่อ

## แบบฝึก

1. ลบ cluster แล้วกู้กลับ จับเวลา แล้วเขียนรายการว่าอะไรหายไปบ้างใน cluster ของคุณ
2. ก่อนลบรอบที่สอง สำรอง database ของ `orders` ด้วย `pg_dump` แล้วทำให้ข้อมูลกลับมาครบ
3. เขียน runbook กู้ระบบที่รวมทั้งสองข้อ พร้อม Sealed Secrets ลำดับไหนต้องมาก่อน
4. ทำ checklist ในหัวข้อ 5 กับ lab ข้อไหนไม่ผ่านบ้าง

<details><summary>แนวตอบ</summary>

1. ข้อมูลใน Redis และ PostgreSQL, ของที่ `kubectl apply` เองโดยไม่ผ่าน Git และของเสริมที่ลงด้วย `addons.sh`
2. ต้องกู้**หลัง** database ขึ้น และจัดการกับตารางที่ migration สร้างไว้แล้ว เช่น กู้ลง database ว่างโดยปิด auto-sync ชั่วคราว
3. cluster → controller ของ Sealed Secrets และกุญแจ → Argo CD → `root.yaml` → ข้อมูล → ตรวจจากมุมผู้ใช้
4. เกือบทุกข้อ นั่นคือระยะห่างระหว่าง lab กับ production
</details>

## เช็กความเข้าใจ

1. cluster หาย แต่ Git อยู่ครบ จะเสียอะไร
2. ทำไมอัปเกรด Argo CD กลางวันได้โดยผู้ใช้ไม่กระทบ
3. `argocd admin export` ทำไมต้องเก็บเป็นความลับ
4. ถ้า Argo CD ดูแลตัวเองแล้วตั้งค่าผิดจนล่ม ทำอย่างไร

<details><summary>เฉลย</summary>

1. ข้อมูลใน volume, secret ที่ไม่ได้สำรอง และทุกอย่างที่ไม่เคยเข้า Git
2. มันไม่ได้อยู่ในเส้นทางของ request และเมื่อกลับมาก็อ่านสภาพล่าสุดจาก Git
3. มี Secret ของ Argo CD อยู่ข้างใน
4. แก้ใน Git แล้ว `kubectl apply --server-side --force-conflicts -k argocd` ด้วยมือ
</details>

## อ่านต่อ

- [Disaster Recovery](https://argo-cd.readthedocs.io/en/stable/operator-manual/disaster_recovery/) · [Security](https://argo-cd.readthedocs.io/en/stable/operator-manual/security/)
- [Flux: Get started](https://fluxcd.io/flux/get-started/)

## ลบ lab

```bash
kind delete cluster --name lab
```

```bash
./git-server.sh stop
```

[← 9.9](9-debug.md) · [↑ บทที่ 9](../09-gitops.md) · [ถัดไป: บท 10 Observability และ SRE →](../10-observability-sre.md)
