# 9.7 Secret ใน GitOps

**จบตอนนี้ทำได้:** เอารหัสผ่านออกจาก Git สองวิธี เลือกวิธีที่เหมาะกับทีม และเปลี่ยนรหัสได้โดยรู้ว่า Pod เห็นเมื่อไร

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [9.6](6-platform.md), [8.5 ConfigMap และ Secret](../k8s/5-config.md)

## 1. ปัญหาที่เราวางไว้เอง

GitOps บอกว่าทุกอย่างอยู่ใน Git แล้วรหัสผ่านล่ะ ดูใน `orders/kustomization.yaml`

```yaml
secretGenerator:
  - name: orders-db
    literals: [password=lab-only]
```

ทุกคนที่อ่าน repo ได้ อ่านรหัส production ได้ และ `kind: Secret` ที่เป็น base64 ก็**ไม่ต่างกัน** base64 คือการเขียนอีกแบบ ไม่ใช่การเข้ารหัส

| วิธี | ใน Git มี | ความจริงอยู่ที่ | เหมาะกับ |
|---|---|---|---|
| **Sealed Secrets** | ค่าที่เข้ารหัสแล้ว | กุญแจใน cluster | ทีมเล็ก cluster เดียว ไม่มี secret manager |
| **External Secrets Operator** | ที่อยู่ของค่า | AWS Secrets Manager, Vault ฯลฯ | มี cloud อยู่แล้ว หลาย cluster |
| SOPS | ค่าที่เข้ารหัสแล้ว | KMS หรือกุญแจ age | Flux รองรับในตัว Argo CD ต้องมี plugin |

[เอกสาร Argo CD](https://argo-cd.readthedocs.io/en/stable/operator-manual/secret-management/) แนะนำให้**ถอดรหัสที่ cluster ปลายทาง** (สองวิธีแรก) และเตือนหนัก ๆ เรื่องให้ Argo CD ถอดเอง เพราะมันเก็บ manifest ที่ render แล้วแบบอ่านได้ใน Redis

## 2. Sealed Secrets

controller ใน cluster ถือกุญแจคู่หนึ่ง ใครก็เข้ารหัสด้วยกุญแจสาธารณะได้ แต่ถอดได้เฉพาะใน cluster นั้น

```bash
./addons.sh sealed
kubectl -n orders create secret generic orders-db \
  --from-literal=password=lab-only --dry-run=client -o yaml \
  | kubeseal -o yaml \
  | kubectl annotate --local -f - argocd.argoproj.io/sync-wave=-2 -o yaml \
  > work/config/orders/secret.yaml
```

```yaml
apiVersion: bitnami.com/v1alpha1
kind: SealedSecret
metadata:
  name: orders-db
  namespace: orders
  annotations: { argocd.argoproj.io/sync-wave: "-2" }
spec:
  encryptedData:
    password: AgCcVUP+82m84idzZjzZNwZ6prx8oKRsFgJ4/gnppHrlr+4EuwmTj8ahO5f5vB1p...
```

ไฟล์นี้อยู่ใน repo สาธารณะได้ แก้ `kustomization.yaml`: เพิ่ม `- secret.yaml` ใน `resources` และลบ `secretGenerator` ทั้งก้อน แล้ว push

```console
             Secret        orders-db   Succeeded  Pruned    pruned
bitnami.com  SealedSecret  orders-db   Synced     Healthy   sealedsecret.bitnami.com/orders-db created

Normal   Unsealed   sealedsecret/orders-db   SealedSecret unsealed successfully
```

Argo CD ลบ Secret แบบอ่านได้ แล้ว controller สร้าง Secret ชื่อเดิมจากตัวที่เข้ารหัส แอปไม่ต้องแก้อะไร

> **กับดัก: ลืม sync wave** ตอนเขียน test ของบทนี้เราลืมบรรทัด `annotate` SealedSecret จึงอยู่ wave 0 ส่วน Job migrate อยู่ wave -1 แล้ว CI ก็ค้าง
>
> ```console
> migrate-555fk   0/1   CreateContainerConfigError
> Error: secret "orders-db" not found
> orders: waiting for completion of hook batch/Job/migrate
> ```
>
> Job รอ Secret ส่วน Secret รอ Job จบ เป็นการล็อกกันเองแบบเดียวกับ[ตอน 9.5](5-database.md)

### ผูกกับ namespace และชื่อ

เอาไฟล์เดียวกันไปใช้ใน namespace อื่น

```console
Failed to unseal: no key could decrypt secret (password)
```

ตั้งใจให้เป็นแบบนี้ ไม่อย่างนั้นทีมอื่นที่เห็นไฟล์จะ copy ไปถอดใน namespace ของตัวเองได้

### กุญแจหาย = ทุกอย่างหาย

เราลบกุญแจของ controller แล้ว restart เหมือน cluster ถูกสร้างใหม่

```console
Warning   ErrUnsealFailed   sealedsecret/t   Failed to unseal: no key could decrypt secret (a)
```

SealedSecret ทุกไฟล์ใน Git กลายเป็นขยะ ต้องสำรองกุญแจไว้**นอก cluster และนอก Git**

```bash
kubectl -n kube-system get secret -l sealedsecrets.bitnami.com/sealed-secrets-key -o yaml > key.yaml   # เก็บในที่ปลอดภัย
```

เราใส่ไฟล์นี้คืนแล้ว restart controller Secret ถูกสร้างทันที controller สร้างกุญแจใหม่เพิ่มทุก 30 วัน (ของเก่ายังเก็บไว้ถอด) **จึงต้องสำรองซ้ำเป็นประจำ** ไม่ใช่ครั้งเดียว

## 3. External Secrets Operator (ESO)

ใน Git มีแค่ว่าไปเอาที่ไหน

```yaml
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: orders-db
spec:
  refreshInterval: 15s        # ระบบจริงใช้ 1h ก็พอ
  secretStoreRef: { kind: SecretStore, name: aws }
  target: { name: orders-db }
  data:
    - secretKey: password
      remoteRef: { key: prod/orders/db, property: password }
```

ลองกับ AWS จำลองใน lab

```bash
./addons.sh eso
./eso/put.sh lab-only                                    # ใส่ค่าใน Secrets Manager จำลอง
kubectl -n orders create secret generic aws-lab-key --from-literal=id=lab --from-literal=secret=lab
cp eso/orders-secret.yaml work/config/orders/secret.yaml
git -C work/config commit -am "orders: ExternalSecret" && git -C work/config push
```

```console
SecretStore     aws         Synced  Healthy   store validated
ExternalSecret  orders-db   Synced  Healthy   secret synced
```

### ไก่กับไข่

ESO ต้องมีกุญแจไปเปิดตู้กุญแจ ใน lab คือ Secret `aws-lab-key` ที่สร้างด้วยมือ ซึ่งเป็นข้อเสีย **บน EKS ไม่ต้องมี** ใช้ IAM role ของ ServiceAccount (EKS Pod Identity หรือ IRSA) ให้ role นั้นอ่านได้เฉพาะ `prod/orders/*` จึงไม่มีรหัสถาวรอยู่ที่ไหนเลย ดูวิธีทำที่[ตอน 8.15](../k8s/15-eks-apps.md)

### เปลี่ยนรหัสแล้ว Pod เห็นเมื่อไร

```bash
./eso/put.sh new-password
```

| ที่ไหน | เห็นค่าใหม่ |
|---|---|
| Secret ใน cluster | 14 วินาที (ตาม `refreshInterval`) |
| Pod ที่อ่านเป็น env | **ไม่เห็นเลย** จนกว่าจะ restart |

Argo CD ขึ้น `Synced` ตลอด เพราะ Git ไม่ได้เปลี่ยน ทางแก้มีสามแบบ: mount เป็นไฟล์แล้วให้แอปอ่านซ้ำ, ใช้ [Reloader](https://github.com/stakater/Reloader) restart ให้ หรือ `kubectl rollout restart` ใน runbook

**เปลี่ยนรหัส database โดยไม่หยุด** ใช้แนวคิด expand/contract อีกครั้ง: สร้างผู้ใช้ตัวที่สอง → เปลี่ยน secret ไปใช้ตัวใหม่ → restart แอป → ลบตัวเก่า ถ้าเปลี่ยนรหัสของผู้ใช้เดิมตรง ๆ จะมีช่วงที่ Pod เก่าต่อไม่ได้

## 4. รหัสที่เคยอยู่ใน Git แล้ว

เราย้ายไป SealedSecret แล้ว ลองหาใน Git

```bash
git -C work/config log -p --all -S 'password=lab-only' -- orders/kustomization.yaml | grep password
```

```console
+    literals: [password=lab-only]
```

ยังอยู่ในประวัติ ใครที่ clone ไปแล้วก็มีสำเนา **ต้องเปลี่ยนรหัสจริงเสมอ** การลบประวัติเป็นเรื่องรอง ทำหลังเปลี่ยนรหัส ไม่ใช่แทน

ลำดับเมื่อพบ: เปลี่ยนรหัส → ตรวจ log ว่ามีใครใช้ → ย้ายไปวิธีที่ถูก → เปิดการตรวจไม่ให้เกิดซ้ำ

## 5. กันไม่ให้กลับไปทำแบบเดิม

สองชั้น ชั้นแรกใน CI คือ `check.sh` ของ[ตอน 9.3](3-repo.md) ชั้นสองใน AppProject เปิดบรรทัดที่ comment ไว้

```yaml
  namespaceResourceBlacklist:
    - { group: "", kind: Secret }
```

Argo CD จะไม่ยอมสร้าง Secret จาก Git ตรง ๆ เลย ส่วน Secret ที่ controller สร้างไม่ได้ผ่าน Argo CD จึงไม่ถูกห้าม เปิดเมื่อย้ายครบทุกตัวแล้ว

## 6. เลือกอย่างไร

- มี AWS/GCP/Azure/Vault แล้ว → **ESO** เปลี่ยนรหัสที่เดียวได้ทุก cluster และมีบันทึกว่าใครอ่าน
- cluster เดียว ไม่มี cloud → **Sealed Secrets** พร้อมแผนสำรองกุญแจ
- ใช้ Flux และไม่อยากมี controller เพิ่ม → **SOPS**

คำตอบที่ไม่ดีคือ "repo เป็น private อยู่แล้ว" คนที่ออกจากบริษัท, เครื่องที่ถูกขโมย และ CI ที่ clone repo ล้วนมีสำเนา

## 7. ทดสอบแล้วและยังไม่ได้ทดสอบ

ทดสอบจริง: ทุกคำสั่งข้างบน และ[ชุด `secrets`](../../labs/gitops/test.sh) ใน CI **ไม่ได้ทดสอบ:** AWS Secrets Manager ตัวจริง, IRSA/Pod Identity และ SOPS ตัวจำลองไม่ตรวจสิทธิ์ ดังนั้น IAM policy ที่ผิดจะผ่านใน lab แต่ไม่ผ่านของจริง

## แบบฝึก

1. ย้าย `orders-db` ไปเป็น SealedSecret ตรวจด้วย `check.sh` ว่าไม่พบ secret แล้ว
2. ทำกุญแจหายแล้วกู้คืน จดขั้นตอนเป็น runbook
3. เปลี่ยนไปใช้ ESO เปลี่ยนรหัสใน Secrets Manager แล้วพิสูจน์ว่า Pod ยังเห็นค่าเก่า
4. เปิด `namespaceResourceBlacklist` แล้วลอง push Secret ธรรมดา

<details><summary>แนวตอบ</summary>

1. ถ้ายังเจอ แปลว่าลบ `secretGenerator` ไม่หมด
2. ต้องมี: เก็บที่ไหน ใครเข้าถึงได้ สำรองถี่แค่ไหน และลองกู้ล่าสุดเมื่อไร
3. `kubectl -n orders exec deployment/orders -- printenv PGPASSWORD` เทียบกับค่าใน Secret
4. ขึ้น `is not permitted in project shop`
</details>

## เช็กความเข้าใจ

1. ทำไม base64 ไม่ใช่การเข้ารหัส
2. สร้าง cluster ใหม่จาก Git แล้ว SealedSecret ทุกตัวพัง ขาดอะไร
3. เปลี่ยนรหัสแล้ว Argo CD ยังขึ้น `Synced` ถูกหรือผิด
4. ย้าย secret ออกจาก Git แล้ว งานเสร็จหรือยัง

<details><summary>เฉลย</summary>

1. ใครก็ถอดได้โดยไม่ต้องมีกุญแจ
2. กุญแจของ controller ที่ต้องสำรองไว้และใส่คืนก่อน
3. ถูก Git เก็บแค่ที่อยู่ ซึ่งไม่ได้เปลี่ยน
4. ยัง ค่าเดิมอยู่ในประวัติ ต้องเปลี่ยนรหัส
</details>

## อ่านต่อ

- [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets) · [External Secrets Operator](https://external-secrets.io/latest/)
- [Argo CD: Secret Management](https://argo-cd.readthedocs.io/en/stable/operator-manual/secret-management/)
- [EKS Pod Identity](https://docs.aws.amazon.com/eks/latest/userguide/pod-identities.html)

[← 9.6](6-platform.md) · [↑ บทที่ 9](../09-gitops.md) · [ถัดไป: 9.8 Blue-green และ canary →](8-progressive.md)
