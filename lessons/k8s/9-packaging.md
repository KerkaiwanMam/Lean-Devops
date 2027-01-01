# 8.9 หลาย environment ด้วย Kustomize และ Helm

**จบตอนนี้ทำได้:** ใช้ manifest ชุดเดียวกับ dev และ prod โดยไม่ copy เขียน chart ของตัวเอง ติดตั้งของคนอื่น และย้อนกลับเมื่ออัปเดตพัง

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [8.4](4-release.md), [8.5](5-config.md)

## 1. ปัญหาของการ copy

dev กับ prod ต่างกันแค่จำนวน Pod, tag และ config แต่ copy ไฟล์แล้วแก้ ผ่านไปสามเดือนสองชุดจะต่างกันในจุดที่ไม่มีใครตั้งใจ มีสองวิธีแก้

| | Kustomize | Helm |
|---|---|---|
| แนวคิด | มีของกลาง แล้ว *แก้ทับ* | แม่แบบที่เติมค่าในช่องว่าง |
| ไฟล์ยังเป็น YAML ปกติไหม | ใช่ | ไม่ มี `{{ }}` |
| ติดตั้งเพิ่ม | ไม่ต้อง อยู่ใน `kubectl -k` | ต้อง |
| จำว่าติดตั้งอะไรไว้ | ไม่ | จำ ย้อนกลับและถอนได้ |
| เหมาะกับ | แอปของเราเอง | แจกให้คนอื่นใช้ และติดตั้งของคนอื่น |

ใช้ทั้งคู่ในที่เดียวกันเป็นเรื่องปกติ: Helm ติดตั้ง ingress กับ monitoring ส่วนแอปเราใช้ Kustomize

## 2. Kustomize

```text
kustomize/
  base/        ← ของกลาง: demo.yaml, redis.yaml
  dev/         ← ต่างจากของกลางตรงไหน
  prod/
```

[`dev/kustomization.yaml`](../../labs/k8s/kustomize/dev/kustomization.yaml)

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: dev
resources:
  - ../base
  - namespace.yaml
replicas:
  - { name: demo, count: 1 }
images:
  - { name: demo, newTag: "2" }
patches:
  - path: no-pdb.yaml
```

อ่านเหมือนรายการความต่าง: คนละ namespace, 1 ตัว, tag 2, ไม่มี PDB (มี Pod เดียวแล้ว PDB ที่ต้องเหลือ 2 จะทำให้ drain ไม่ได้ ตอน 8.7)

**ดูผลก่อนใช้เสมอ**

```bash
kubectl kustomize kustomize/dev      # พิมพ์ YAML ที่ได้ ไม่แตะ cluster
kubectl diff -k kustomize/dev        # เทียบกับของจริง
kubectl apply -k kustomize/dev
```

### configMapGenerator: แก้ config แล้วเกิด rollout เอง

```yaml
configMapGenerator:
  - name: demo-config
    literals:
      - GREETING=สวัสดีจาก prod
```

ชื่อจะมีรหัสของเนื้อหาต่อท้าย และทุกที่ที่อ้างถึงถูกแก้ตาม เปลี่ยนข้อความแล้ว `diff`

```console
-            name: demo-config-tm2m2t97d5
+            name: demo-config-dt26k6fh28
```

ชื่อเปลี่ยน → `template` เปลี่ยน → rolling update แก้ปัญหา "แก้ config แล้วแอปไม่เปลี่ยน" ของตอน 8.5 ของเก่ายังค้างอยู่ใน cluster ตั้งใจให้เป็นแบบนั้นเพื่อย้อนกลับได้ ลบเองเป็นระยะ หรือให้ GitOps ลบ

### CI เปลี่ยน tag อย่างไร

```bash
cd kustomize/prod && kustomize edit set image demo=ghcr.io/you/demo:abc1234
```

แล้ว commit ไฟล์นั้น Git จึงบอกได้เสมอว่า prod ใช้เวอร์ชันไหน เป็นฐานของ GitOps ในบท 9

## 3. Helm

**Chart** คือกล่องที่มีแม่แบบ **values** คือค่าที่เติม **release** คือการติดตั้งหนึ่งครั้งที่มีชื่อ chart เดียวติดตั้งหลาย release ได้

```text
chart/
  Chart.yaml           ← ชื่อและเวอร์ชัน
  values.yaml          ← ค่าเริ่มต้น
  values.schema.json   ← ค่าแบบไหนใช้ได้
  templates/demo.yaml
```

```yaml
# templates/demo.yaml บางส่วน
spec:
  replicas: {{ .Values.replicas }}
  ...
          image: "{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}"
          {{- with .Values.redisUrl }}
          env:
            - name: REDIS_URL
              value: {{ . | quote }}
          {{- end }}
          resources:
            {{- toYaml .Values.resources | nindent 12 }}
```

`{{-` ตัดช่องว่างข้างหน้า `nindent 12` ขึ้นบรรทัดใหม่แล้วเยื้อง 12 ช่อง แม่แบบทำงานกับ *ตัวหนังสือ* ไม่รู้จัก YAML การเยื้องผิดจึงเป็นปัญหาอันดับต้นของคนเขียน chart

```bash
helm lint chart
helm template x chart --set replicas=5     # ดู YAML ที่ได้ ไม่แตะ cluster
helm install shop chart --namespace web --create-namespace --wait --timeout 90s
```

### อัปเดตแล้วพัง

ใส่ tag ที่ไม่มี พร้อมตัวเลือกให้ย้อนกลับเอง (Helm 4)

```console
$ helm upgrade shop chart --set-string image.tag=9 --wait --timeout 10s --rollback-on-failure
Error: UPGRADE FAILED: release shop failed, and has been rolled back due to rollback-on-failure being set:
  resource Deployment/helm2/shop not ready. status: InProgress, message: Updated: 1/2

$ helm history shop
REVISION   STATUS       DESCRIPTION
1          superseded   Install complete
2          superseded   Upgrade complete
3          failed       Upgrade "shop" failed: ... not ready ...
4          deployed     Rollback to 2
```

**ต้องมี `--wait`** ไม่อย่างนั้น Helm บอกว่าสำเร็จทันทีที่ส่งไฟล์ เหมือน `kubectl apply` ใน Helm 3 ตัวเลือกนี้ชื่อ `--atomic`

### สามกับดักที่เราเจอจริง

**1. `--set image.tag=2` กลายเป็นตัวเลข**

```console
Error: UPGRADE FAILED: values don't meet the specifications of the schema(s) ...
- at '/image/tag': got number, want string
```

ใช้ `--set-string` หรือใส่ในไฟล์ด้วยเครื่องหมายคำพูด เรื่องเดียวกับ `3.10` ที่กลายเป็น `3.1` ในตอน 5.8 เราเห็นเพราะมี `values.schema.json` ถ้าไม่มี tag แบบ `1e10` หรือ commit ที่เป็นเลขล้วนจะเพี้ยนเงียบ ๆ

**2. พิมพ์ชื่อค่าผิด**

```console
$ helm upgrade shop chart --set replica=3
- at '': additional properties 'replica' not allowed
```

ไม่มี schema แล้ว Helm จะรับค่าที่ไม่รู้จักโดยไม่เตือน คนติดตั้งเชื่อว่าได้ 3 ตัว **ถ้าเขียน chart ให้คนอื่นใช้ เขียน schema ด้วย**

**3. อัปเดตครั้งใหม่ลืมค่าเก่า**

release อยู่ที่ `demo:2` แล้วสั่ง `helm upgrade shop chart --set replicas=3` ผลจริง

```console
demo:1 3
```

**tag กลับไปเป็นค่าเริ่มต้น** เพราะไม่ได้ส่งค่าเดิมมาด้วย เก็บค่าทั้งหมดไว้ในไฟล์ใน Git แล้วใช้ `-f values-prod.yaml` ทุกครั้ง อย่าใช้ `--set` สะสม

### test ที่ผ่านด้วยเหตุผลผิด

CI ของบทนี้มีขั้น "อัปเดตที่เสียต้องล้ม" รอบแรกเขียว แต่ใน log คือ

```console
Error: unknown flag: --rollback-on-failure
```

เครื่องนั้นมี Helm 3 คำสั่งล้มเพราะไม่รู้จักตัวเลือก ไม่ใช่เพราะ image เสีย เราแก้ให้ตรวจว่ามี `Rollback to 2` ในประวัติด้วย **test ที่คาดว่าจะล้ม ต้องตรวจว่าล้มด้วยเหตุผลที่ถูก**

## 4. ติดตั้งของคนอื่น

```bash
helm show values <chart> > defaults.yaml        # มีอะไรให้ปรับ
helm template x <chart> -f my-values.yaml       # จะสร้างอะไรบ้าง
helm install ... --version 1.2.3                # ระบุเวอร์ชันเสมอ
```

- [ ] อ่าน YAML ที่ได้ โดยเฉพาะ `ClusterRole` และ `privileged`
- [ ] ตรวจว่ามาจากเจ้าของโครงการจริง
- [ ] เก็บ `my-values.yaml` กับเลขเวอร์ชันใน Git
- [ ] ใครอ่าน Secret ใน namespace ได้ เห็นค่าทุกตัวที่เคยส่งให้ Helm

ข้อสุดท้ายเพราะ Helm เก็บประวัติไว้เป็น Secret

```console
NAME                         TYPE                 DATA
sh.helm.release.v1.shop.v1   helm.sh/release.v1   1
sh.helm.release.v1.shop.v2   helm.sh/release.v1   1
```

## 5. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

Kustomize (v5.8.3 ใน kubectl v1.38.0) และ Helm v4.3.3 รันจริงทั้งในเครื่องและบน GitHub Actions ยังไม่ได้ลอง: `kustomize edit`, การส่ง chart เข้า registry และ Helm 3

## แบบฝึก

1. เพิ่ม `staging` ที่มี 2 ตัวและ HPA
2. แก้ `GREETING` ของ prod แล้วดูว่า Pod ถูกแทนที่เอง
3. เพิ่ม PDB ใน chart ให้มีเฉพาะเมื่อ `replicas` มากกว่า 1
4. ติดตั้งสอง release จาก chart เดียวใน namespace เดียว ต้องไม่ชนกัน
5. **ทำให้พัง:** ลบ `values.schema.json` แล้วทำกับดักข้อ 1 และ 2 อีกครั้ง ดูว่าใครเตือน
6. **โจทย์ซ่อม:** `helm upgrade` ใน pipeline เขียวทุกครั้ง แต่ Pod ใหม่ `ImagePullBackOff`

<details><summary>แนวตอบข้อ 6</summary>

ขาด `--wait` Helm จบเมื่อส่งไฟล์เสร็จ เพิ่ม `--wait --timeout` และ `--rollback-on-failure`
</details>

## เช็กความเข้าใจ

1. แอปของทีมเอง มี dev กับ prod เลือกอะไร
2. ทำไมชื่อ ConfigMap จาก Kustomize ต้องมีรหัสต่อท้าย
3. `helm upgrade --set replicas=3` ทำให้ tag เปลี่ยนได้อย่างไร
4. คำสั่งไหนดู YAML ที่จะได้โดยไม่แตะ cluster

<details><summary>เฉลย</summary>

1. Kustomize ก็พอ อ่านง่ายและไม่ต้องติดตั้งเพิ่ม
2. ค่าเปลี่ยนแล้วชื่อเปลี่ยน จึงเกิด rollout และย้อนกลับได้
3. ค่าที่ไม่ได้ส่งมากลับไปเป็นค่าเริ่มต้นใน `values.yaml`
4. `kubectl kustomize` และ `helm template`
</details>

## อ่านต่อ

- [Kustomize](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/)
- [Helm docs](https://helm.sh/docs/)

[← 8.8](8-security.md) · [ถัดไป: 8.10 ไล่ปัญหา →](10-debug.md)
