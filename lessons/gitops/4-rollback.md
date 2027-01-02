# 9.4 Rollback ผ่าน Git

**จบตอนนี้ทำได้:** ย้อนเวอร์ชันในไม่กี่วินาทีโดย Git ยังตรงกับความจริง และรู้ว่าเมื่อไรย้อนไม่ได้

**เวลา:** ประมาณ 1 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [9.3](3-repo.md)

## 1. ซ้อมให้พังก่อน

```bash
./release.sh dev 9      # ไม่มี image นี้
```

```console
Sync Status:        Synced to main (76c92a7)
Health Status:      Progressing

NAME                    READY   STATUS
demo-6f854697b7-t8hlf   1/1     Running
demo-79c4bbc5f9-wd8cp   0/1     ErrImagePull
```

ผู้ใช้ยังใช้ตัวเก่าได้ แต่ deploy ค้าง

## 2. ทางที่ใช้ไม่ได้

คำสั่งชื่อตรงกับที่ต้องการที่สุด

```console
$ argocd app rollback shop-dev 3
rpc error: code = FailedPrecondition desc = rollback cannot be initiated when auto-sync is enabled
```

มันมีเหตุผล: ถ้าย้อน cluster โดย Git ยังบอกว่า 9 รอบถัดไป `selfHeal` ก็เอา 9 กลับมา `kubectl rollout undo` จาก[บท 8](../k8s/4-release.md) ก็แพ้แบบเดียวกัน

**เมื่อใช้ GitOps แล้ว การย้อนต้องเกิดที่ Git เท่านั้น**

## 3. ทางที่ถูก

```bash
cd work/config
git pull
git revert --no-edit HEAD
git push
```

```console
[main fe8c5e4] Revert "dev: demo 9"
healthy หลัง push 2275 ms

NAME                    READY   STATUS    RESTARTS   AGE
demo-6f854697b7-t8hlf   1/1     Running   0          81s
```

**2.3 วินาที** เร็วขนาดนี้เพราะ Pod ตัวเดิมยังไม่ถูกปิด Kubernetes แค่เลิกเปิดตัวใหม่ ถ้าเวอร์ชันเสียขึ้นครบทุกตัวแล้ว ต้องเปิดตัวเก่าใหม่ จะนานเท่ากับการ deploy หนึ่งรอบ

ประวัติบอกทุกอย่างโดยไม่ต้องเขียนรายงานเพิ่ม

```console
fe8c5e4 Revert "dev: demo 9"
76c92a7 dev: demo 9
08c1653 dev: เอา banner ออก
```

ใช้ `revert` (เพิ่ม commit ที่กลับค่า) **ไม่ใช่** `reset` แล้ว force push ประวัติ deploy จะหาย และสำเนาของคนอื่นจะพัง ทบทวนได้ที่ [Git 3](../git/3-recover.md)

## 4. ใน prod ต้องผ่าน PR ด้วยไหม

ควร แต่ต้องเร็ว ตกลงไว้ก่อนเกิดเหตุ

| วิธี | เร็ว | แลกกับ |
|---|---|---|
| ปุ่ม **Revert** ใน GitHub → PR → คนอนุมัติหนึ่งคน → merge | นาที | ต้องมีคนที่สองตื่น |
| ให้คนเข้าเวร merge revert เองได้ แล้วตรวจย้อนหลัง | นาที | ต้องไว้ใจและมีบันทึก |
| ปิด auto-sync แล้ว `argocd app rollback` | วินาที | **Git ไม่ตรงกับของจริง** จนกว่าจะแก้ตาม |

ข้อสุดท้ายเก็บไว้ใช้เมื่อ Git server ล่ม อย่าลืมว่าต้องกลับมาทำ Git ให้ตรงก่อนเปิด auto-sync คืน

CI ที่ตรวจ repo config ต้องเร็วด้วย ถ้าใช้ 15 นาที การย้อนก็ใช้ 15 นาที

## 5. revert อะไรบ้างที่ไม่ช่วย

| เปลี่ยนอะไรไป | revert แล้ว |
|---|---|
| image, จำนวน, env | กลับครบ |
| ConfigMap ที่ mount แบบชื่อคงที่ | ค่ากลับ แต่ Pod อาจต้อง restart ใช้ `configMapGenerator` ([8.9](../k8s/9-packaging.md)) |
| ลบ PVC ไปแล้วด้วย prune | ได้ PVC ใหม่ **ว่างเปล่า** |
| database migration | **schema ไม่ย้อน** ตอนหน้าทั้งตอน |
| secret ที่เผลอ commit | ยังอยู่ในประวัติ ต้องเปลี่ยนรหัส ([9.7](7-secrets.md)) |
| email ที่ส่งไปแล้ว เงินที่ตัดไปแล้ว | ไม่ |

ดังนั้นคำถาม "ย้อนได้ไหม" ต้องตอบ**ก่อน** merge ใส่ไว้ใน template ของ PR

## 6. revert แบบเลือก commit

commit ล่าสุดไม่ใช่ตัวปัญหาเสมอไป repo config มีหลายแอปปนกัน

```bash
git log --oneline -5 -- shop/prod      # เฉพาะที่กระทบ prod
git revert --no-edit <commit>
```

ถ้า revert แล้วชนกัน (conflict) เพราะมี commit ทับบรรทัดเดียวกัน ไม่ต้องสู้กับมันตอนตีสอง แก้เลขเวอร์ชันเป็นตัวที่รู้ว่าดีตรง ๆ แล้ว commit ผลเหมือนกัน

**หนึ่ง commit ต่อหนึ่งเรื่อง** คือสิ่งที่ทำให้หัวข้อนี้ง่าย ถ้า commit เดียวเปลี่ยนทั้งเวอร์ชัน, memory และ Ingress การย้อนเวอร์ชันจะพาอีกสองอย่างไปด้วย

## 7. นับเวลาให้เป็น

เวลากู้ระบบไม่ใช่ 2.3 วินาที แต่เป็น

```text
เริ่มพัง → รู้ตัว → ตัดสินใจย้อน → เปิด PR และอนุมัติ → sync → ผู้ใช้หาย
```

ส่วนที่ GitOps ทำให้สั้นคือสองช่วงท้าย ช่วงที่ยาวที่สุดมักเป็น "รู้ตัว" ซึ่งเป็นเรื่องของ[บท 10](../10-observability-sre.md) และ "ตัดสินใจ" ซึ่งสั้นลงได้ด้วยกติกาง่าย ๆ: **ถ้าเพิ่ง deploy แล้วมีอาการ ย้อนก่อน หาสาเหตุทีหลัง** ทั้งเส้นนี้คือ *failed deployment recovery time* ใน[บท 0](../00-foundations.md)

## แบบฝึก

1. ปล่อย `demo:9` ไป dev แล้วย้อน จับเวลาตั้งแต่กด push จน `Healthy` ทำ 3 รอบ
2. ทำซ้ำโดยปิด webhook (ลบในหน้า Settings → Webhooks ของ Gitea) ต่างกันเท่าไร
3. ปล่อย `demo:flaky` ไป dev ซึ่งเปิดได้ปกติแต่ตอบ 500 บางครั้ง Argo CD ขึ้นสถานะอะไร แล้วคุณจะรู้ได้อย่างไรว่าต้องย้อน
4. เขียน runbook ย้อนเวอร์ชัน prod ไม่เกิน 10 บรรทัด ให้เพื่อนที่ไม่เคยทำลองทำตาม

<details><summary>แนวตอบ</summary>

1. ควรอยู่ระดับไม่กี่วินาที
2. เพิ่มขึ้นได้ถึงราว 3 นาที ต้องรออย่างมากหนึ่งรอบ
3. `Synced` และ `Healthy` เพราะ readiness ผ่าน Argo CD ไม่รู้เรื่องคุณภาพของคำตอบ ต้องมี metric ซึ่งตอน 9.8 จะให้มันย้อนเอง
4. จุดที่คนใหม่มักติดคือหา commit ไหน และใครอนุมัติได้
</details>

## เช็กความเข้าใจ

1. ทำไม `kubectl rollout undo` ไม่ได้ผลถาวรในระบบที่เปิด `selfHeal`
2. ทำไม revert ครั้งนี้ใช้แค่ 2 วินาที และเมื่อไรจะนานกว่านี้
3. `git revert` กับ `git reset --hard` + force push ต่างกันอย่างไรในมุมของการ deploy

<details><summary>เฉลย</summary>

1. Git ยังสั่งเวอร์ชันใหม่อยู่ Argo CD จึงเอากลับมา
2. Pod ตัวเก่ายังอยู่ ถ้าเวอร์ชันใหม่ขึ้นครบแล้วต้องเปิดตัวเก่าใหม่ทุกตัว
3. revert เก็บว่าเคย deploy อะไรและย้อนเมื่อไร ส่วน force push ลบหลักฐานและทำให้สำเนาของคนอื่นพัง
</details>

## อ่านต่อ

- [git revert](https://git-scm.com/docs/git-revert) · [GitHub: Reverting a pull request](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/incorporating-changes-from-a-pull-request/reverting-a-pull-request)
- [DORA: Software delivery performance metrics](https://dora.dev/guides/dora-metrics-four-keys/)

[← 9.3](3-repo.md) · [↑ บทที่ 9](../09-gitops.md) · [ถัดไป: 9.5 ลำดับงานและ database →](5-database.md)
