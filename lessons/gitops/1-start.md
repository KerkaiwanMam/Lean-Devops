# 9.1 GitOps คืออะไร และ Application ตัวแรก

**จบตอนนี้ทำได้:** อธิบายได้ว่า GitOps ต่างจาก `kubectl apply` ใน CI อย่างไร ติดตั้ง Argo CD และให้มันสร้างแอปจาก Git

**เวลา:** ประมาณ 1 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [8.9 Kustomize และ Helm](../k8s/9-packaging.md), [5.6 Deploy](../cicd/6-deploy.md)

## 1. ปัญหา: ไม่มีใครรู้ว่าอะไรรันอยู่จริง

หลังบท 8 คุณมี manifest ใน Git และมี cluster วิธีเชื่อมสองอย่างที่ตรงที่สุดคือให้ CI สั่ง `kubectl apply` ใช้ได้ แต่มีสามเรื่องที่จะเจอเมื่อเวลาผ่านไป

1. **CI ต้องถือกุญแจของ cluster** ใครแก้ workflow ได้ก็สั่ง production ได้
2. **มีคนแก้ cluster ตรง ๆ** ตอนดึกเพื่อแก้เหตุด่วน แล้วลืมเอากลับเข้า Git สัปดาห์ต่อมา pipeline รันทับ ปัญหาเดิมกลับมา
3. **ตอบไม่ได้ว่าตอนนี้รันอะไรอยู่** Git บอกว่าสั่งอะไรไป ไม่ได้บอกว่าตอนนี้เป็นอย่างนั้นหรือเปล่า

GitOps แก้ด้วยการวางโปรแกรมตัวหนึ่งไว้**ใน** cluster ให้มันอ่าน Git เอง เทียบกับของจริงเอง แล้วปรับให้ตรงกันตลอดเวลา

```mermaid
flowchart LR
  subgraph push["แบบ push"]
    CI1[CI] -->|"kubectl apply<br/>ถือกุญแจ cluster"| K1[cluster]
  end
  subgraph pull["แบบ GitOps (pull)"]
    CI2[CI] -->|แก้เลขเวอร์ชัน| G[(repo config)]
    A[Argo CD<br/>อยู่ใน cluster] -->|อ่าน| G
    A -->|เทียบและปรับ| K2[cluster]
  end
```

ถ้าคุณเข้าใจ controller จาก[ตอน 8.2](../k8s/2-workloads.md) แล้ว GitOps คือวงเดียวกัน ขยายออกไปอีกชั้น: Deployment ดูแลให้ Pod ตรงกับ spec ส่วน Argo CD ดูแลให้ spec ตรงกับ Git

## 2. หลัก 4 ข้อ

[OpenGitOps](https://opengitops.dev/) กลุ่มงานภายใต้ CNCF นิยามไว้สี่ข้อ

| หลัก | แปลว่า | ผิดเมื่อ |
|---|---|---|
| **Declarative** | บอกผลลัพธ์ที่ต้องการ ไม่ใช่ขั้นตอน | repo มีแต่ script |
| **Versioned and immutable** | ทุกเวอร์ชันเก็บไว้ ย้อนดูได้ แก้ย้อนหลังไม่ได้ | ใช้ tag `latest` เพราะ commit เดิมได้ของคนละตัว |
| **Pulled automatically** | ตัวที่อยู่ใน cluster เป็นฝ่ายดึง | CI เป็นฝ่ายยัดเข้าไป |
| **Continuously reconciled** | เทียบและแก้ตลอด ไม่ใช่เฉพาะตอน deploy | ปิดการแก้กลับอัตโนมัติ (ค่าเริ่มต้นของ Argo CD!) |

สองข้อแรก pipeline แบบเดิมก็ทำได้ สองข้อหลังคือส่วนที่เป็น GitOps จริง

**ข้อเสียที่ต้องยอมรับ:** มีระบบเพิ่มอีกหนึ่งตัวที่ต้องดูแลและอัปเกรด, secret เก็บใน Git ตรง ๆ ไม่ได้ ([9.7](7-secrets.md)), CI ไม่รู้ทันทีว่า deploy สำเร็จไหม เพราะงานของ CI จบตั้งแต่ push, และงานที่ต้องเรียงขั้นตอนอย่างการแก้ database คิดยากขึ้น ([9.5](5-database.md)) ถ้ามีแอปเดียว เครื่องเดียว คนเดียว วิธีใน[ตอน 5.6](../cicd/6-deploy.md) ง่ายกว่าและพอแล้ว

## 3. Argo CD กับ Flux

สองตัวที่ใช้กันมาก ทั้งคู่เป็นโครงการระดับ graduated ของ CNCF

| | Argo CD | Flux |
|---|---|---|
| หน้าเว็บ | มีมาให้ ดีมาก | ไม่มีในตัว |
| สิทธิ์ผู้ใช้ | มีระบบของตัวเอง | ใช้ RBAC ของ Kubernetes |
| แนวคิด | ตัวเดียวครบ | ชิ้นเล็กหลายตัวประกอบกัน |

เราใช้ **Argo CD** เพราะหน้าเว็บช่วยให้เห็นภาพตอนเรียน แนวคิดในบทนี้ย้ายไปใช้กับ Flux ได้เกือบหมด เทียบละเอียดใน[ตอน 9.10](10-operate.md)

## 4. เปิด lab

```bash
cd labs/gitops
./up.sh
source env.sh
```

`up.sh` ทำสี่อย่าง: สร้าง cluster ของบท 8, เปิด Git server ([Gitea](https://about.gitea.com/)) ไว้นอก cluster, ติดตั้ง Argo CD แล้ว login ให้ ครั้งแรกใช้เวลาหลายนาทีเพราะต้องโหลด image

ทำไมต้องมี Git server เอง ไม่ใช้ GitHub: cluster ในเครื่องคุณไม่มีที่อยู่สาธารณะ GitHub จึงส่ง webhook มาหาไม่ได้ และในบทนี้เราจะทำ repo พังหลายรอบ ทำในที่ของตัวเองสบายใจกว่า หลักการเหมือนกันทุกอย่าง

ตรวจว่าใช้ได้

```console
$ argocd version --short
argocd: v3.6.7+…
argocd-server: v3.6.7+…
```

ข้างใน Argo CD มีหลาย Pod รู้จักสามตัวนี้ก็ไล่ปัญหาได้แล้ว

| ตัว | หน้าที่ | เสียแล้วเป็นอย่างไร |
|---|---|---|
| `repo-server` | ดึง Git แล้ว render (Kustomize/Helm) เป็น YAML | ทุกแอปขึ้น `Unknown` |
| `application-controller` | เทียบกับ cluster และสั่ง apply | ของเดิมรันต่อ แต่ไม่มีอะไรอัปเดต |
| `argocd-server` | หน้าเว็บ และ API ของคำสั่ง `argocd` | deploy ยังทำงานตามปกติ แค่เข้าดูไม่ได้ |

## 5. repo config

Argo CD อ่าน repo ชื่อ `dev/config` มีสำเนาให้คุณแก้ที่ `work/config`

```text
shop/           แอป demo กับ Redis จากตอน 8.9
  base/
  dev/          1 ตัว   image demo:2
  prod/         3 ตัว   image demo:1
orders/         ระบบสั่งซื้อจำลอง ใช้ในตอน 9.5
argocd/         ไฟล์ที่บอก Argo CD ว่าให้ดูแลอะไร
```

สังเกตว่า**แยกจาก repo โค้ดของแอป** เหตุผลอยู่ใน[ตอน 9.3](3-repo.md)

## 6. Application ตัวแรก

`Application` คือ custom resource ที่ตอบสองคำถาม: เอามาจากไหน และไปลงที่ไหน

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: shop-dev
  namespace: argocd
spec:
  project: default
  source:
    repoURL: http://gitea:3000/dev/config.git
    targetRevision: main
    path: shop/dev
  destination:
    server: https://kubernetes.default.svc   # cluster ที่ Argo CD อยู่
    namespace: dev
```

```bash
kubectl apply -f work/config/argocd/shop-dev.yaml
argocd app get shop-dev
```

```console
Sync Policy:        Manual
Sync Status:        OutOfSync from main (8644111)
Health Status:      Missing

GROUP  KIND         NAMESPACE  NAME   STATUS     HEALTH   HOOK  MESSAGE
       Namespace               dev    OutOfSync  Missing
       Service      dev        demo   OutOfSync  Missing
       Service      dev        redis  OutOfSync  Missing
apps   Deployment   dev        demo   OutOfSync  Missing
apps   StatefulSet  dev        redis  OutOfSync  Missing
```

มันอ่าน Git แล้ว รู้ว่าต้องมีห้าอย่าง แต่ยังไม่ลงมือ เพราะเราไม่ได้เปิด sync อัตโนมัติ ดูก่อนว่าจะเกิดอะไร เหมือน `terraform plan`

```bash
argocd app diff shop-dev
```

แล้วสั่ง

```bash
argocd app sync shop-dev
```

```console
Sync Status:        Synced to main (8644111)
Health Status:      Progressing

Phase:              Succeeded
Duration:           1s
Message:            successfully synced (all tasks run)
```

**sync เสร็จใน 1 วินาที แต่แอปยังไม่พร้อม** (`Progressing`) Argo CD แค่ส่ง YAML ให้ Kubernetes ส่วนการเปิด Pod เป็นงานของ Kubernetes ต่อ รออีกไม่กี่วินาทีจึงเป็น `Healthy` ความต่างนี้สำคัญจนเป็นเรื่องแรกของตอนหน้า

## 7. มันจำได้อย่างไรว่าอันไหนเป็นของมัน

```console
$ kubectl -n dev get service demo -o jsonpath='{.metadata.annotations.argocd\.argoproj\.io/tracking-id}'
shop-dev:/Service:dev/demo
```

ทุกอย่างที่ Argo CD สร้างมี annotation บอกเจ้าของ ของที่ไม่มีป้ายนี้มันจะไม่ยุ่ง แปลว่าคุณเอา Argo CD เข้ามาใน cluster ที่มีของอยู่แล้วได้ทีละแอป และถ้าของที่มีอยู่ตรงกับ Git มันจะติดป้ายแล้วรับไปดูแลต่อโดยไม่สร้างใหม่

## 8. หน้าเว็บ

```bash
kubectl -n argocd port-forward service/argocd-server 8080:80
```

เปิด <http://localhost:8080> ใช้ผู้ใช้ `admin` กับรหัสที่ `up.sh` พิมพ์ไว้ กดเข้า `shop-dev` จะเห็นเป็นต้นไม้: Application → Deployment → ReplicaSet → Pod กดที่ Pod ดู log และ event ได้

ใช้หน้าเว็บเพื่อ**ดู** ปุ่ม Sync, Delete และ Edit กดได้ แต่ถ้าแก้ผ่านปุ่ม ก็กลับไปเป็นปัญหาข้อ 2 ของหัวข้อแรก

## 9. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

ทุกอย่างในบทนี้รันจริงบน kind เครื่องเดียว และรันซ้ำใน [CI](../../.github/workflows/gitops-lab.yml) ด้วย image ทางการ **ยังไม่ได้ทดสอบ** กับ cluster จริงบน cloud, การ login แบบ SSO, TLS และการติดตั้งแบบ HA

## แบบฝึก

1. สร้าง Application ของ `prod` จาก `work/config/argocd/shop-prod.yaml` แล้ว sync ก่อนกด เขียนเดาไว้ว่าจะมี Pod กี่ตัว image อะไร
2. หยุด `repo-server` (`kubectl -n argocd scale deployment argocd-repo-server --replicas=0`) แล้วสั่ง `argocd app get shop-dev --hard-refresh` แอปของผู้ใช้เป็นอย่างไร จากนั้นเปิดคืน
3. เขียนสองย่อหน้าอธิบายหัวหน้าว่าทีมที่มี 2 แอปควรหรือไม่ควรใช้ GitOps ต้องมีข้อเสียอย่างน้อยสองข้อ

<details><summary>แนวตอบ</summary>

1. `demo` 3 ตัว image `demo:1` และ Redis 1 ตัว
2. สถานะดูไม่ได้ หรือขึ้น error แต่แอปของผู้ใช้ทำงานปกติ เพราะ Argo CD ไม่ได้อยู่ในเส้นทางของ request
3. ไม่มีคำตอบเดียว ควรพูดถึงระบบที่ต้องดูแลเพิ่ม, secret และประโยชน์เรื่องกุญแจกับ drift ถ้าสรุปว่ายังไม่ควร ก็เป็นคำตอบที่ดีได้
</details>

## เช็กความเข้าใจ

1. CI สั่ง `kubectl apply` จาก Git ทุกครั้งที่ merge นี่คือ GitOps หรือยัง
2. `OutOfSync` กับ `Missing` ต่างกันอย่างไร
3. Argo CD ล่มหนึ่งชั่วโมง ผู้ใช้เห็นอะไร
4. ทำไม tag `latest` จึงขัดกับหลักข้อ 2

<details><summary>เฉลย</summary>

1. ยัง ขาดข้อ 3 และ 4 ไม่มีใครดึงเอง และไม่มีใครเทียบหลัง deploy จบ
2. `OutOfSync` คือ Git กับ cluster ไม่ตรงกัน `Missing` คือของนั้นไม่มีอยู่ใน cluster
3. ไม่เห็นอะไร แอปรันต่อ แค่ deploy ใหม่ไม่ได้และไม่มีใครแก้ drift
4. commit เดิมให้ผลต่างกันตามวันที่ดึง ย้อน Git กลับไปก็ไม่ได้ของเดิม
</details>

## อ่านต่อ

- [OpenGitOps: หลัก 4 ข้อฉบับเต็ม](https://opengitops.dev/)
- [Argo CD: Architecture](https://argo-cd.readthedocs.io/en/stable/operator-manual/architecture/)

[↑ บทที่ 9](../09-gitops.md) · [ถัดไป: 9.2 Sync →](2-sync.md)
