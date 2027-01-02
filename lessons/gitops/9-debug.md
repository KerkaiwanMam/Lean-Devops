# 9.9 ไล่ปัญหา Argo CD

**จบตอนนี้ทำได้:** จากสถานะที่เห็น บอกได้ว่าปัญหาอยู่ที่ Git, ที่ Argo CD หรือที่ Kubernetes ภายในหนึ่งนาที

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + โจทย์ซ่อม 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [9.5](5-database.md), [8.10 ไล่ปัญหา Kubernetes](../k8s/10-debug.md)

## 1. ของเดินผ่านห้าด่าน

```mermaid
flowchart LR
  A["1 อ่าน Git"] --> B["2 render<br/>Kustomize/Helm"] --> C["3 อนุญาตไหม<br/>AppProject"] --> D["4 apply<br/>wave, hook"] --> E["5 Kubernetes<br/>เปิด Pod"]
```

หาว่าหยุดที่ด่านไหนก่อน แล้วค่อยหาสาเหตุ

| เห็น | ด่าน |
|---|---|
| Sync `Unknown` + `ComparisonError` | 1 หรือ 2 |
| `InvalidSpecError`, `is not permitted in project` | 3 |
| `OutOfSync` และมี `SyncFailed` หรือ `Retrying` | 4 |
| `OutOfSync` ไม่มี error | ยังไม่ถูกสั่ง: ปิด automated, prune หรือ selfHeal |
| **`Synced`** แต่ไม่ Healthy | 5 ออกจาก Argo CD ไปใช้[ตอน 8.10](../k8s/10-debug.md) |

## 2. คำสั่งตามลำดับ

```bash
argocd app get NAME                 # 1. สถานะ, CONDITION, MESSAGE  ส่วนใหญ่จบตรงนี้
argocd app get NAME --refresh       # 2. บังคับอ่าน Git ใหม่ เผื่อเห็นของเก่า
argocd app diff NAME                # 3. ต่างกันตรงไหน
argocd app history NAME             # 4. เริ่มผิดตั้งแต่ commit ไหน
kubectl -n argocd get application NAME -o jsonpath='{.status.operationState.message}'   # 5. sync ล่าสุดว่าอะไร
```

อ่านบรรทัด `Sync Status: … from main (fe8c5e4)` ทุกครั้ง **ถ้าเลข commit ไม่ใช่ตัวล่าสุด ปัญหาคือมันยังไม่เห็นของคุณ** ไม่ใช่ของคุณผิด

## 3. ข้อความที่เจอบ่อย

ทุกบรรทัดมาจากการทำให้พังจริงใน lab

| ข้อความ | สาเหตุ | แก้ |
|---|---|---|
| `app path does not exist` | `path` ผิด | ดูชื่อโฟลเดอร์ ตัวเล็กใหญ่มีผล |
| `unable to resolve 'master' to a commit SHA` | branch หรือ tag ไม่มี | `targetRevision` |
| `kustomize build … failed exit status 1` | render ไม่ผ่าน | ทำซ้ำในเครื่องด้วย `kubectl kustomize` |
| `connection error … dial tcp …:8081: connection refused` | `repo-server` ล่ม | ดู Pod ใน `argocd` ไม่ใช่ repo ของคุณ |
| `namespaces "x" not found` | ไม่มี namespace | `CreateNamespace=true` |
| `field is immutable` | แก้ช่องที่แก้ไม่ได้ | คืนค่าเดิม หรือสร้างชื่อใหม่ |
| `SharedResourceWarning` | สองแอปเป็นเจ้าของของชิ้นเดียว | เหลือเจ้าของเดียว |
| `waiting for completion of hook` | Job ยังไม่จบ หรือ Pod ของมันเปิดไม่ขึ้น | `kubectl logs job/…`, `describe pod` |
| `auto-sync will wipe out all resources` | Git ว่าง | ดูว่าใครลบอะไร **อย่ารีบเปิด allowEmpty** |
| `rollback cannot be initiated when auto-sync is enabled` | ย้อนผิดที่ | `git revert` |

> **Health ขึ้น `Healthy` ได้ทั้งที่ไม่มีอะไรรันอยู่เลย** โจทย์ข้อ 1–3 ขึ้นแบบนี้ เพราะไม่มีของให้ประเมิน อ่าน Sync ก่อนเสมอ

## 4. แก้แล้ว push แล้ว แต่มันไม่เอา

กับดักนี้ทำให้เราเสียเวลานานที่สุดตอนเขียนบทนี้ เราทำโจทย์ข้อ 4, 5, 7, 9 พัง push เฉลยที่ถูกต้องเข้าไป แล้วทั้งสี่ข้อยังพังอยู่

```console
OutOfSync Missing | one or more objects failed to apply, reason: namespaces "gdrill-4" not found.
Retrying attempt #2 at 2027-01-01T21:37:15Z.
```

sync ที่ล้มจะลองใหม่เอง 5 ครั้ง เว้น 5, 10, 20, 40, 80 วินาที แต่**ทุกครั้งลองกับ commit เดิม** commit ใหม่ของคุณต้องรอจนครบ ซึ่งรวมแล้วเกินสองนาทีครึ่ง ระหว่างนั้นสั่ง sync เองก็ไม่ได้

```console
$ argocd app sync drill-4
another operation is already in progress
```

**แก้เฉพาะหน้า:** ยกเลิกรอบที่ค้าง

```bash
argocd app terminate-op drill-4
```

ทั้งสี่ข้อหายภายใน 15 วินาที

**แก้ถาวร:** ให้การลองใหม่ใช้ commit ล่าสุด

```yaml
syncPolicy:
  automated: { prune: true, selfHeal: true }
  retry: { limit: 5, refresh: true }
```

เราทดลองข้อ 7 ซ้ำด้วยค่านี้ push เฉลยแล้วหายเองใน 16 วินาทีโดยไม่ต้องทำอะไร ไฟล์ใน `platform/` จึงตั้งไว้ให้แล้ว

## 5. Synced กับ OutOfSync สลับไม่หยุด

มีสองฝ่ายแก้ของชิ้นเดียวกัน หาว่าอีกฝ่ายคือใคร

```bash
kubectl -n NS get deployment NAME -o yaml --show-managed-fields | grep manager:
```

| อีกฝ่าย | แก้ |
|---|---|
| HPA | [ตอน 9.2](2-sync.md) หัวข้อ 5 |
| Application อีกตัว | ลบตัวที่เกิน |
| webhook ที่เติมค่าให้ (sidecar, ค่า default) | `ignoreDifferences` เฉพาะช่องนั้น |
| Helm chart ที่สุ่มรหัสใหม่ทุกครั้งที่ render | ส่งค่าคงที่เข้าไป หรือใช้ ESO |
| คน | คุยกัน |

`ignoreDifferences` ที่กว้างเกินไปคือการปิดตา ระบุ kind และช่องให้แคบที่สุด

## 6. ลบไม่ไป

Application ค้างที่ `Deleting` เพราะ finalizer รอให้ของข้างในหายก่อน สาเหตุที่พบบ่อยคือ cluster ปลายทางเข้าไม่ถึง หรือของข้างในติด finalizer ของตัวเอง

ลบ finalizer ทิ้งจะหายทันที แต่แปลว่า**เลิกเก็บกวาด** ของจริงค้างอยู่โดยไม่มีเจ้าของ ตรวจก่อนว่าเหลืออะไร

```bash
kubectl get all -A -o json | jq -r '.items[] | select(.metadata.annotations["argocd.argoproj.io/tracking-id"] // "" | startswith("NAME:")) | "\(.kind) \(.metadata.namespace)/\(.metadata.name)"'
```

## 7. โจทย์ซ่อม 10 ข้อ

```bash
cd labs/gitops/drills
./drill.sh start 1
argocd app get drill-1
./drill.sh check 1
```

อาการ ระดับ และเฉลยอยู่ใน [README ของโจทย์](../../labs/gitops/drills/README.md) ทำข้อ 1–4 ติดกันก่อน ข้อ 9 เก็บไว้ท้ายสุด ทุกข้อถูกรันใน CI ว่าพังก่อนแก้ และผ่านหลังแก้จริง

จดทุกข้อเป็นสามบรรทัด: เห็นอะไร → เข้าใจผิดว่าอะไร → จริง ๆ คืออะไร บรรทัดกลางมีค่าที่สุด และเป็นคำตอบสัมภาษณ์ชั้นดี

## เช็กความเข้าใจ

1. `Synced` แต่ผู้ใช้เข้าไม่ได้ ควรดู Argo CD ต่อไหม
2. ทุกแอปขึ้น `Unknown` พร้อมกัน คาดว่าอะไรเสีย
3. push ตัวแก้แล้ว 2 นาทียังเห็น error เดิม ทำอะไรสองอย่าง
4. ทำไมไม่ควรใส่ `ignoreDifferences` ทั้ง `/spec`

<details><summary>เฉลย</summary>

1. ไม่ ไปไล่ที่ Kubernetes: Pod, Service, endpoint หรือไม่ก็ Git สั่งผิดตั้งแต่แรก
2. `repo-server` หรือ Git server เพราะเป็นของที่ทุกแอปใช้ร่วมกัน
3. ดูเลข commit ในสถานะ แล้วดูว่ามี `Retrying` ไหม ถ้ามี `terminate-op`
4. drift ทุกอย่างจะมองไม่เห็น เท่ากับไม่ได้ใช้ GitOps
</details>

## อ่านต่อ

- [Argo CD: FAQ](https://argo-cd.readthedocs.io/en/stable/faq/) · [Resource Health](https://argo-cd.readthedocs.io/en/stable/operator-manual/health/)

[← 9.8](8-progressive.md) · [↑ บทที่ 9](../09-gitops.md) · [ถัดไป: 9.10 ดูแล Argo CD →](10-operate.md)
