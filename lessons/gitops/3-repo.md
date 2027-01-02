# 9.3 โครง repo และทางเดินจาก commit ถึง production

**จบตอนนี้ทำได้:** ออกแบบ repo config, ปล่อยเวอร์ชันไป dev อัตโนมัติและไป prod ผ่าน pull request โดย CI ไม่ต้องมีสิทธิ์ใน cluster

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [9.2](2-sync.md), [5.5 Build และ publish](../cicd/5-build-publish.md)

## 1. ทางเดินทั้งเส้น

```mermaid
flowchart LR
  D[push โค้ด] --> CI["CI ของแอป<br/>test, build, push image"]
  CI -->|"commit: tag ใหม่"| M[("repo config<br/>shop/dev")]
  M --> A1[Argo CD] --> DEV[dev]
  CI -->|"เปิด PR"| PR{{"PR: shop/prod<br/>คนตรวจ"}}
  PR -->|merge| M2[("repo config<br/>shop/prod")]
  M2 --> A2[Argo CD] --> PROD[prod]
```

CI แตะสองอย่าง: registry กับ repo config **ไม่มีเส้นจาก CI ไปหา cluster เลย** กุญแจของ cluster จึงไม่ต้องอยู่ใน GitHub

## 2. แยก repo โค้ดกับ repo config

| เหตุผล | ถ้ารวมกัน |
|---|---|
| เปลี่ยนจำนวน Pod ไม่ควรต้อง build ใหม่ | แก้ YAML แล้ว CI ทั้งชุดรัน |
| ประวัติอ่านง่าย | commit ของบอทปนกับ commit ของคน |
| คนที่แก้โค้ดได้ ไม่จำเป็นต้องปล่อย prod ได้ | สิทธิ์แยกกันไม่ได้ |
| ไม่วนซ้ำ | CI push เข้า repo ตัวเอง แล้ว CI รันอีกรอบ |

[เอกสาร Argo CD](https://argo-cd.readthedocs.io/en/stable/user-guide/best_practices/) แนะนำแบบแยก ทีมเล็กที่มีแอปเดียวรวมไว้ก่อนก็ได้ ขอให้อยู่คนละโฟลเดอร์และกรอง path ของ CI

## 3. environment คือโฟลเดอร์ ไม่ใช่ branch

```text
shop/
  base/                 ส่วนที่เหมือนกัน
  dev/kustomization.yaml      images: [{ name: demo, newTag: "2" }]
  prod/kustomization.yaml     images: [{ name: demo, newTag: "1" }]
```

แบบ branch (`dev`, `staging`, `prod`) ดูเป็นธรรมชาติ แต่มีปัญหาเมื่อใช้จริง

- merge จาก `dev` ไป `prod` พาทุกอย่างไปด้วย รวมค่าที่ตั้งใจให้ต่าง เช่น จำนวน Pod
- ถาม "prod ต่างจาก dev ตรงไหน" ต้องเทียบข้าม branch แบบโฟลเดอร์ใช้ `diff shop/dev shop/prod`
- hotfix เข้า `prod` แล้วลืมเอากลับ branch ค่อย ๆ ห่างกัน

แบบโฟลเดอร์ **การเลื่อนขั้นคือการคัดลอกเลขเวอร์ชันหนึ่งบรรทัด**

**ต้องใช้ tag ที่ไม่ซ้ำ** เช่น `sha-4f2a91c` หรือ digest ถ้า push image ใหม่ทับ tag เดิม Git ไม่เปลี่ยน Argo CD ก็ไม่ทำอะไรเลย ใน lab เราใช้ `1`, `2`, `3` เพื่อให้อ่านง่าย

## 4. CI แก้ repo config อย่างไร

[`release.sh`](../../labs/gitops/release.sh) ทำหน้าที่แทน CI สาระมีสามบรรทัด

```bash
kustomize edit set image demo=demo:3     # แก้เลข
git commit -am "dev: demo 3"
git push                                 # dev: เข้า main เลย   prod: เปิด PR
```

ลอง dev

```bash
./release.sh dev 3
kubectl -n dev get deployment demo --watch
```

ลอง prod (สร้าง `shop-prod` จากแบบฝึก 9.1 และเปิด automated ก่อน)

```console
$ ./release.sh prod 3
e5abe83 prod: demo 3
เปิด PR #1: http://localhost:3000/dev/config/pulls/1
```

ตอนนี้ prod ยังเป็น `demo:1` เปิดลิงก์ดู diff จะเห็นบรรทัดเดียว นี่คือสิ่งที่ผู้อนุมัติต้องอ่าน

```console
$ ./release.sh merge 1
merge PR #1 แล้ว
deployment "demo" successfully rolled out
```

5 วินาทีจาก merge ถึง 3 Pod ใหม่ครบ

**ใน GitHub Actions** ขั้นนี้คือ checkout repo config ด้วย token ที่เขียนได้เฉพาะ repo นั้น ใช้ [GitHub App token](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/making-authenticated-api-requests-with-a-github-app-in-a-github-actions-workflow) ไม่ใช่ PAT ของคน เพราะ `GITHUB_TOKEN` ปกติเขียนข้าม repo ไม่ได้

> **กับดัก: push ชนกัน** สองแอป push พร้อมกัน ตัวหลังโดน `rejected` pipeline จริงต้อง `git pull --rebase` แล้วลองใหม่ เราเจอเองตอนรันโจทย์ซ่อม 10 ข้อพร้อมกัน ต้องใส่วนลองใหม่ใน `drill.sh`

### ทางเลือก: ให้ Argo CD เฝ้า registry

[Argo CD Image Updater](https://argocd-image-updater.readthedocs.io/) ดู registry แล้วแก้ Git ให้ CI ไม่ต้องรู้จัก repo config เลย เหมาะกับ dev ส่วน prod ยังควรผ่าน PR

## 5. ตรวจก่อน merge

หลังจาก merge ไม่มีใครกั้นแล้ว CI ของ repo config จึงเป็นด่านสุดท้าย [`check.sh`](../../labs/gitops/check.sh) ทำสองอย่าง

```bash
kubectl kustomize "$dir" | kubeconform -strict -kubernetes-version 1.37.0   # render ได้ และถูก schema
grep -rnE '^kind: Secret$|^secretGenerator:' --include='*.yaml' .           # ไม่มี secret ใน Git
```

ลองกับ repo ของเรา

```console
$ ./check.sh work/config
== ./orders
Summary: 7 resources found parsing stdin - Valid: 7, Invalid: 0, Errors: 0, Skipped: 0
./orders/kustomization.yaml:17:secretGenerator:
พบ Secret ที่อ่านได้ใน Git
```

จับได้จริง และเป็นของจริงที่เราวางไว้ แก้ในตอน 9.7 ตัวอย่าง workflow อยู่ใน [`ci/config-repo.yml`](../../labs/gitops/ci/config-repo.yml)

`-ignore-missing-schemas` ทำให้ custom resource ที่ไม่รู้จักถูกข้าม ดูช่อง `Skipped` เสมอ **"ผ่าน" ที่ข้ามไปครึ่งหนึ่งไม่ใช่ผ่าน**

### ดูผลกับ cluster จริง ก่อน merge

```bash
git -C work/config fetch
argocd app diff shop-prod --revision "$(git -C work/config rev-parse origin/release/prod-2)"
```

```console
===== apps/Deployment prod/demo ======
<         image: demo:3
---
>         image: demo:2
```

ใส่ผลนี้เป็นคอมเมนต์ใน PR ผู้ตรวจจะเห็นสิ่งที่เปลี่ยนจริง ไม่ใช่แค่ diff ของไฟล์ซึ่งซ่อนผลของ `base` (ใช้ชื่อ branch ที่มี `/` ตรง ๆ แล้วเราเจอ `unable to resolve … to a commit SHA` ใช้เลข commit แทนแน่นอนกว่า)

## 6. ตั้งค่า repo config ให้เท่ากับ production

ใคร merge ได้ = คนนั้น deploy ได้ ดังนั้นปกป้องเหมือนปกป้อง cluster

- [ ] `main` push ตรงไม่ได้ ยกเว้นบอทของ dev
- [ ] `shop/prod/` ต้องมีคนอนุมัติ ใช้ [`CODEOWNERS`](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners)
- [ ] CI ต้องผ่าน
- [ ] ห้าม force push เพราะประวัติคือบันทึกการ deploy

ข้อสุดท้ายได้ของแถม: คำถามของผู้ตรวจสอบว่า "ใครเปลี่ยน prod เมื่อวันที่ 3 ใครอนุมัติ" ตอบด้วย `git log shop/prod`

## 7. จะรู้ได้อย่างไรว่า deploy สำเร็จ

CI จบตั้งแต่ push ไม่ได้แปลว่าผู้ใช้ได้ของใหม่ มีสามทาง

| วิธี | เหมาะกับ |
|---|---|
| Argo CD แจ้งเตือนเข้า Slack เมื่อ Degraded ([9.10](10-operate.md)) | ทุกทีม ควรมี |
| Argo CD ส่ง commit status กลับไปที่ repo | คนที่ดูจาก GitHub เป็นหลัก |
| CI รอด้วย `argocd app wait` | ต้องรัน test ต่อหลัง deploy แต่ CI ต้องต่อ Argo CD ได้ |

## แบบฝึก

1. ปล่อย `demo:3` ไป dev แล้วเปิด PR ไป prod ก่อน merge เขียนรายการที่คุณจะตรวจในฐานะผู้อนุมัติ
2. เพิ่ม environment `staging` เป็นโฟลเดอร์ใหม่ เริ่มจาก copy ของ dev ต้องแก้กี่ไฟล์
3. ทำให้ `kustomization.yaml` พังใน branch แล้วให้ `check.sh` จับได้
4. เขียน workflow ของแอปที่ build แล้วเปิด PR ไป repo config ใช้ repo จริงของคุณบน GitHub

<details><summary>แนวตอบ</summary>

1. เวอร์ชันนี้ผ่าน dev มานานแค่ไหน, เปลี่ยนเฉพาะที่คิดไหม, มี migration ไหม, ถ้าต้องถอยจะถอยอย่างไร
2. สองไฟล์ คือ `kustomization.yaml` และ `namespace.yaml` ส่วน Application ใหม่จะหายไปเมื่อใช้ ApplicationSet ใน 9.6
3. ข้อความควรบอกชื่อไฟล์ที่ผิด
4. เทียบกับ [5.5](../cicd/5-build-publish.md) จุดที่มักพลาดคือสิทธิ์ของ token
</details>

## เช็กความเข้าใจ

1. CI ของแอปต้องมีสิทธิ์อะไรบ้างในแบบนี้
2. push image ใหม่ทับ tag `dev` แล้วทำไมไม่มีอะไรเกิดขึ้น
3. ทำไมใช้โฟลเดอร์แทน branch
4. `kubeconform` ผ่าน แปลว่า deploy แล้วจะใช้ได้ไหม

<details><summary>เฉลย</summary>

1. push เข้า registry และเขียน repo config เท่านั้น
2. Git ไม่เปลี่ยน สิ่งที่ Argo CD เทียบจึงเหมือนเดิม ใช้ tag ที่ไม่ซ้ำ
3. เลื่อนเฉพาะเลขเวอร์ชันได้ เทียบกันง่าย และค่าที่ตั้งใจให้ต่างไม่ถูก merge ทับ
4. ไม่ มันตรวจแค่รูปร่างของ YAML image ที่ไม่มีจริงก็ผ่าน
</details>

## อ่านต่อ

- [Argo CD: Best Practices](https://argo-cd.readthedocs.io/en/stable/user-guide/best_practices/)
- [Kustomize: Components](https://kubectl.docs.kubernetes.io/guides/config_management/components/) เมื่อ environment เริ่มซ้ำกันบางส่วน

[← 9.2](2-sync.md) · [↑ บทที่ 9](../09-gitops.md) · [ถัดไป: 9.4 Rollback →](4-rollback.md)
