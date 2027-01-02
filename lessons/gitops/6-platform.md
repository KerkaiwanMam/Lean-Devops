# 9.6 หลายแอป หลายทีม: app-of-apps, ApplicationSet, AppProject

**จบตอนนี้ทำได้:** สร้างทั้งระบบจากไฟล์เดียว เพิ่ม environment ด้วยการเพิ่มโฟลเดอร์ และกันไม่ให้ทีมหนึ่งทำเกินขอบเขต

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [9.5](5-database.md), [8.8 RBAC](../k8s/8-security.md)

## 1. ใครสร้าง Application

ตั้งแต่ 9.1 เราสร้าง Application ด้วย `kubectl apply` เอง แล้วก็ `patch` มันอีกหลายครั้ง สิ่งที่ตั้งค่า GitOps จึง**ไม่อยู่ใน GitOps** ไม่มีใครรู้ว่า `shop-dev` เปิด prune ไว้ไหม และถ้า cluster หาย ต้องนั่งนึก

แต่ Application ก็คือ YAML ธรรมดา เอาใส่ Git แล้วให้ Application อีกตัวดูแลได้ เรียกว่า **app-of-apps**

```mermaid
flowchart TD
  H["kubectl apply -f root.yaml<br/>ครั้งเดียว"] --> R[Application: root]
  R -->|"โฟลเดอร์ platform/"| P[AppProject: shop]
  R --> O[Application: orders]
  R --> S[ApplicationSet: shop]
  S -->|"shop/dev"| D[Application: shop-dev]
  S -->|"shop/prod"| PR[Application: shop-prod]
```

## 2. เปลี่ยนมาใช้

```bash
cp -R platform work/config/
git -C work/config add . && git -C work/config commit -m "platform" && git -C work/config push
kubectl apply -f root.yaml
```

```console
NAME              PROJECT  STATUS  HEALTH   SYNCPOLICY  PATH
argocd/orders     shop     Synced  Healthy  Auto-Prune  orders
argocd/root       default  Synced  Healthy  Auto-Prune  platform
argocd/shop-dev   shop     Synced  Healthy  Auto-Prune  shop/dev
argocd/shop-prod  shop     Synced  Healthy  Auto-Prune  shop/prod
```

`shop-dev` ที่เราสร้างด้วยมือถูกรับเข้าไปโดยชื่อตรงกัน Pod ไม่ restart จากนี้แก้อะไรก็แก้ใน Git ลอง `kubectl edit application orders` ดู มันจะกลับค่าเอง

## 3. ApplicationSet: แม่พิมพ์ของ Application

ถ้ามี 10 แอป × 3 environment เขียน Application 30 ไฟล์ที่ต่างกันสองคำคือปัญหาเดิมของการ copy [`shop.yaml`](../../labs/gitops/platform/shop.yaml) สร้างให้หนึ่งตัวต่อหนึ่งโฟลเดอร์

```yaml
kind: ApplicationSet
spec:
  goTemplate: true
  goTemplateOptions: [missingkey=error]
  generators:
    - git:
        repoURL: http://gitea:3000/dev/config.git
        revision: main
        directories:
          - path: shop/*
          - { path: shop/base, exclude: true }
  template:
    metadata:
      name: "shop-{{ .path.basename }}"
    spec:
      source: { path: "{{ .path.path }}", ... }
      destination: { namespace: "{{ .path.basename }}", ... }
```

`missingkey=error` ทำให้พิมพ์ชื่อตัวแปรผิดแล้วฟ้อง แทนที่จะได้ค่าว่าง

generator ที่ใช้บ่อย

| Generator | สร้างหนึ่งตัวต่อ | ใช้กับ |
|---|---|---|
| `git` (directories / files) | โฟลเดอร์ หรือไฟล์ config | หลาย environment หลายแอป |
| `list` | รายการที่เขียนเอง | จำนวนน้อยและคงที่ |
| `clusters` | cluster ที่ลงทะเบียนไว้ | ลง agent ทุก cluster |
| `pullRequest` | PR ที่เปิดอยู่ | preview environment ต่อ PR |
| `matrix` | คูณสองตัวข้างบน | ทุกแอป × ทุก cluster |

### เพิ่ม environment

```bash
cd work/config
cp -R shop/dev shop/staging
sed -i 's/: dev$/: staging/' shop/staging/kustomization.yaml shop/staging/namespace.yaml   # macOS ใช้ sed -i ''
git add . && git commit -m "shop: staging" && git push
```

`shop-staging` โผล่ขึ้นมาในราว 1 วินาที แต่

```console
argocd/shop-staging  Unknown  Unknown  InvalidSpecError

application destination server 'https://kubernetes.default.svc' and namespace 'staging'
do not match any of the allowed destinations in project 'shop'
```

นี่ไม่ใช่บั๊ก นี่คือรั้ว

## 4. AppProject: รั้วของทีม

project `default` ที่ใช้มาตลอดอนุญาตทุกอย่าง [`project.yaml`](../../labs/gitops/platform/project.yaml) จำกัดสามเรื่อง

```yaml
kind: AppProject
spec:
  sourceRepos: [http://gitea:3000/dev/config.git]      # เอามาจากไหนได้
  destinations:                                         # ลงที่ไหนได้
    - { server: https://kubernetes.default.svc, namespace: dev }
    - { server: https://kubernetes.default.svc, namespace: prod }
    - { server: https://kubernetes.default.svc, namespace: orders }
  clusterResourceWhitelist:                             # ของระดับ cluster ที่สร้างได้
    - { group: "", kind: Namespace }
```

จะให้มี staging ต้องเพิ่มบรรทัดใน project ซึ่งควรอยู่ในมือทีม platform หลังเพิ่มแล้ว staging เป็น `Healthy` ใน 5 วินาที (ถ้าไม่ขยับ สั่ง `argocd app get shop-staging --refresh` เราเจอครั้งหนึ่งที่ค้างเกือบนาที)

### ทำไมต้องมีรั้ว

Argo CD ถือสิทธิ์ระดับ cluster-admin **ใคร merge เข้า repo ได้ก็ยืมสิทธิ์นั้นได้** ลองเป็นคนร้าย เพิ่มไฟล์นี้ในโฟลเดอร์ของทีม

```yaml
kind: ClusterRoleBinding
metadata: { name: shop-is-admin }
roleRef: { apiGroup: rbac.authorization.k8s.io, kind: ClusterRole, name: cluster-admin }
subjects: [{ kind: ServiceAccount, name: default, namespace: staging }]
```

```console
ClusterRoleBinding  shop-is-admin  SyncFailed
  resource rbac.authorization.k8s.io:ClusterRoleBinding is not permitted in project shop

Error from server (NotFound): clusterrolebindings.rbac.authorization.k8s.io "shop-is-admin" not found
```

ถ้าเป็น project `default` ไฟล์นี้ผ่าน และ Pod ทุกตัวใน namespace นั้นเป็นเจ้าของ cluster **อย่าใช้ `default` กับแอปจริง**

> **ช่องโหว่ที่ต้องรู้ของ app-of-apps:** `root` อยู่ใน project `default` และสร้าง AppProject ได้ ใครแก้โฟลเดอร์ `platform/` ได้ก็ย้ายรั้วได้ ในระบบจริงแยก `platform/` เป็นอีก repo หรือใช้ CODEOWNERS ให้ทีม platform อนุมัติเท่านั้น

## 5. ใครกดอะไรได้: RBAC ของ Argo CD

คนละเรื่องกับ RBAC ของ Kubernetes อันนี้คุมหน้าเว็บกับคำสั่ง `argocd`

```csv
p, role:shop-dev, applications, get,  shop/*,        allow
p, role:shop-dev, applications, sync, shop/shop-dev, allow
p, role:shop-dev, logs,         get,  shop/shop-dev, allow
g, shop-team, role:shop-dev
```

ตรวจก่อนใช้จริงได้

```bash
argocd admin settings rbac validate --policy-file policy.csv
argocd admin settings rbac can role:shop-dev sync applications shop/shop-prod --policy-file policy.csv
```

| ทีม shop ทำ | ผล |
|---|---|
| ดู `shop-prod` | Yes |
| sync `shop-dev` | Yes |
| sync `shop-prod` | **No** |
| ลบ `shop-dev` | **No** |

policy นี้ใส่ใน ConfigMap `argocd-rbac-cm` ส่วน `shop-team` คือชื่อกลุ่มจากระบบ login ขององค์กร (SSO) เราตรวจ policy ด้วยเครื่องมือแล้ว แต่**ไม่ได้ต่อ SSO จริง**

## 6. ลบแล้วเกิดอะไร

```bash
git rm -r shop/staging && git commit -m "ปิด staging" && git push
```

```console
NAME        SYNC STATUS   HEALTH STATUS
orders      Synced        Healthy
root        Synced        Healthy
shop-dev    Synced        Healthy
shop-prod   Synced        Healthy

$ kubectl -n staging get deployment
demo   1/1
```

Application หายไป แต่ของจริงยังอยู่ เพราะเราตั้ง `preserveResourcesOnDeletion: true` ไว้ **ค่าเริ่มต้นของ ApplicationSet คือลบทุกอย่างตาม** นึกภาพว่ามีคนแก้ `path: shop/*` เป็น `path: shops/*` แล้ว generator ได้ศูนย์โฟลเดอร์ ทุก environment หายพร้อมกัน

แลกกันตรง ๆ: เปิดไว้ต้องเก็บกวาดเอง (`kubectl delete namespace staging`) ปิดไว้เสี่ยงหายทั้งชุด สำหรับ prod เราเลือกเก็บกวาดเอง

## 7. หลาย cluster

Argo CD ตัวเดียวดูแลหลาย cluster ได้ด้วย `argocd cluster add` ข้อดีคือดูที่เดียว ข้อเสียคือตัวนั้นถือกุญแจทุก cluster และพังทีเดียวกระทบทุกที่ อีกแบบคือหนึ่ง Argo CD ต่อหนึ่ง cluster โดยอ่าน repo เดียวกัน ทีมที่แยก prod ออกจากที่อื่นอย่างจริงจังมักเลือกแบบหลัง ใน lab เรามี cluster เดียว จึงยังไม่ได้ทดสอบส่วนนี้

## แบบฝึก

1. ย้ายมาใช้ `root.yaml` แล้วลบ `shop-dev` ด้วย `kubectl -n argocd delete application shop-dev` เกิดอะไรขึ้น เพราะใคร
2. เพิ่ม `staging` ให้ครบทั้งโฟลเดอร์และ project ทำเป็นสอง PR ว่าอันไหนควรไปก่อน
3. ทำให้ทีม shop ลง CronJob ไม่ได้ ด้วย AppProject
4. เขียน ApplicationSet แบบ `list` ที่ลง `orders` สอง environment

<details><summary>แนวตอบ</summary>

1. กลับมาในไม่กี่วินาที ApplicationSet controller สร้างคืน ของจริงไม่หาย
2. project ก่อน ไม่อย่างนั้นจะมีช่วงที่ขึ้น `InvalidSpecError`
3. `namespaceResourceBlacklist: [{ group: batch, kind: CronJob }]`
4. ต้องเอาชื่อ environment ไปอยู่ทั้งใน `metadata.name` และ `destination.namespace` ไม่อย่างนั้นชื่อชนกัน
</details>

## เช็กความเข้าใจ

1. app-of-apps กับ ApplicationSet ต่างกันอย่างไร ใช้พร้อมกันได้ไหม
2. นักพัฒนามีสิทธิ์ใน Kubernetes แค่ดู แต่ merge เข้า repo config ได้ เขาทำอะไรได้บ้าง
3. ทำไม `project: default` จึงอันตราย
4. ทีมแก้ pattern ของ ApplicationSet ผิดจนไม่เจอโฟลเดอร์เลย อะไรกันไม่ให้ prod หาย

<details><summary>เฉลย</summary>

1. อันแรกคือ Application ที่ดูแล YAML ของ Application อื่น อันหลังสร้าง Application จากแม่พิมพ์ ใช้พร้อมกันเป็นเรื่องปกติ
2. ทุกอย่างที่ Argo CD ทำได้ภายในรั้วของ project นั้น
3. ไม่จำกัด repo, ปลายทาง หรือชนิดของ resource
4. `preserveResourcesOnDeletion: true`
</details>

## อ่านต่อ

- [Cluster Bootstrapping](https://argo-cd.readthedocs.io/en/stable/operator-manual/cluster-bootstrapping/) · [ApplicationSet](https://argo-cd.readthedocs.io/en/stable/operator-manual/applicationset/)
- [Projects](https://argo-cd.readthedocs.io/en/stable/user-guide/projects/) · [RBAC](https://argo-cd.readthedocs.io/en/stable/operator-manual/rbac/)

[← 9.5](5-database.md) · [↑ บทที่ 9](../09-gitops.md) · [ถัดไป: 9.7 Secret →](7-secrets.md)
