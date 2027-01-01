# 5.6 Deploy และ rollback

**จบตอนนี้ทำได้:** ให้ pipeline ขึ้นเวอร์ชันใหม่บน server ผ่าน SSH ตรวจว่าใช้ได้ ย้อนกลับเองเมื่อพัง และจำกัดว่ากุญแจของ CI ทำอะไรได้บ้าง ทั้งหมดลองได้ในเครื่องตัวเองโดยไม่ต้องเช่า server

**เวลา:** ประมาณ 3 ชั่วโมง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [5.5](5-build-publish.md), [4.5 Compose](../docker/5-compose.md)

## 1. Deploy ที่ดีตอบ 4 คำถาม

1. กำลังขึ้น **เวอร์ชันไหน** → commit SHA
2. รู้ได้อย่างไรว่า **ใช้ได้** → healthcheck และ smoke test
3. ใช้ไม่ได้แล้ว **ทำอะไร** → กลับไปเวอร์ชันก่อนหน้า
4. **กดซ้ำ** แล้วเป็นอะไรไหม → ไม่ ต้องได้ผลเหมือนเดิม (**idempotent**)

script ที่มีแค่ `docker compose pull && docker compose up -d` ตอบได้แค่ครึ่งข้อ มันคืนค่าสำเร็จทันทีที่ container เริ่ม ถึงแอปจะตายในสองวินาทีต่อมา pipeline ก็ยังเขียว

## 2. Script ที่ตอบครบ

[`labs/demo/deploy.sh`](../../labs/demo/deploy.sh) ส่วนหลักคือ

```bash
start() {
  docker compose up --detach --no-build --wait --wait-timeout 60
}

docker compose pull --quiet app

if start; then
  echo "${IMAGE} ${TAG}" > .deployed
  echo "สำเร็จ: ${IMAGE}:${TAG}"
  exit 0
fi

echo "ล้มเหลว: ${IMAGE}:${TAG} ไม่ healthy" >&2
docker compose logs --tail 20 app >&2
# ... อ่านเวอร์ชันเดิมจาก .deployed แล้ว start อีกครั้ง จากนั้น exit 1
```

ทุกบรรทัดมีเหตุผล

- `pull` แยกออกมาก่อน ถ้า tag ผิดหรือ registry ล่ม script จะหยุดตรงนี้โดย **ยังไม่แตะตัวที่รันอยู่**
- `--wait` รอจน healthcheck ผ่าน ไม่ผ่านจะคืนค่าล้มเหลว
- `--no-build` ห้าม build บน server ของที่ขึ้นต้องเป็นตัวที่ทดสอบมาแล้ว
- `.deployed` จำเวอร์ชันล่าสุดที่ **ใช้ได้จริง** จึงเขียนหลังสำเร็จเท่านั้น
- พิมพ์ log ก่อนย้อนกลับ เพราะพอย้อนแล้ว container ตัวที่พังจะหายไปพร้อมหลักฐาน
- ย้อนสำเร็จก็ยัง `exit 1` ระบบปกติแต่เวอร์ชันที่ตั้งใจปล่อยไม่ได้ขึ้น ทีมต้องรู้

## 3. เปิด server จำลอง

คนเรียนเรื่อง deploy มักติดที่ไม่มี server [`labs/cicd/server`](../../labs/cicd/server) จึงเปิดให้สองตัว: registry กับเครื่อง Ubuntu ที่มี Docker และ SSH

```mermaid
flowchart LR
  A[เครื่องเรา<br/>แทน CI runner] -- docker push --> R[(registry :5000)]
  A -- "ssh: deploy v2" --> S
  subgraph S[server จำลอง]
    E[ssh-entry] --> D[deploy.sh] --> C[app + redis]
  end
  R -- docker pull --> D
```

```bash
cd labs/cicd/server
./up.sh
./release.sh v1
```

ผลจริง ตัดบรรทัดของ Docker ที่บอกสถานะออก

```console
localhost:5000/demo:v1
กำลัง deploy registry:5000/demo:v1
สำเร็จ: registry:5000/demo:v1
```

ครั้งแรกใช้ 14.4 วินาที ตรวจด้วยการถาม server ว่ารันอะไรอยู่

```console
$ docker compose exec -T server curl -s http://127.0.0.1:8080/version
{"version":"v1"}
```

`./release.sh v2` แล้วถามใหม่จะได้ `v2` จงติดนิสัยถาม `/version` ทุกครั้ง คำว่า "สำเร็จ" ใน log กับเวอร์ชันที่ผู้ใช้เจอจริงเป็นคนละเรื่องกัน

ใช้โหมด privileged จึง **เปิดในเครื่องฝึกเท่านั้น** เสร็จแล้วปิดด้วย `docker compose down --volumes`

## 4. ปล่อยเวอร์ชันที่พัง

```console
$ ./release.sh v3 --broken
กำลัง deploy registry:5000/demo:v3
container demo-app-1 is unhealthy
ล้มเหลว: registry:5000/demo:v3 ไม่ healthy
app-1  | อ่าน config ไม่ได้
กำลังย้อนกลับไป registry:5000/demo:v2
ย้อนกลับสำเร็จ แต่ deploy ครั้งนี้ถือว่าล้มเหลว
$ echo $?
1
$ docker compose exec -T server curl -s http://127.0.0.1:8080/version
{"version":"v2"}
```

อ่านได้ครบในที่เดียว: พังเพราะ `อ่าน config ไม่ได้` ตอนนี้กลับมาเป็น v2 แล้ว และ exit code เป็น 1

### ผู้ใช้เจออะไรระหว่างนั้น

เรายิง `/healthz` ทุกราวหนึ่งในสี่วินาทีตลอดการ deploy ที่พัง รอคำตอบครั้งละไม่เกินหนึ่งวินาที

```console
      9 200
      3 000
     19 200
```

`000` คือต่อไม่ติด รวมแล้ว **ล่มไปราวสองถึงสามวินาที** เพราะ Compose ปิดตัวเก่าก่อนเปิดตัวใหม่ นี่คือข้อจำกัดที่ต้องรู้ไว้ ถ้ารับไม่ได้ต้องมีหลายตัวหลัง load balancer ([ตอน 4.10](../docker/10-production.md)) หรือใช้ Kubernetes (บท 8)

ตัวเลขนี้มาจากแอปที่ตายทันที ถ้าเวอร์ชันใหม่เปิดขึ้นแต่ไม่ healthy จะล่มนานเท่าเวลาที่ healthcheck ใช้ตัดสิน จึงควรตั้ง `interval` และ `retries` ให้สั้นพอ

### กรณีอื่นที่ลองแล้ว

| ทำอะไร | ผล |
|---|---|
| deploy tag ที่ไม่มี | `registry:5000/demo:nope: not found`, exit 1, v2 ยังรันอยู่ไม่สะดุด |
| deploy v2 ซ้ำ | ไม่มีอะไรเปลี่ยน สำเร็จ |
| host key ไม่ตรง | `Host key verification failed.`, exit 255, ไม่ได้ส่งคำสั่งเลย |

## 5. กุญแจของ CI ควรทำได้แค่ไหน

วิธีที่เห็นทั่วไปคือเอา SSH key ที่เข้า server ได้ใส่ใน secret แล้วสั่งอะไรก็ได้ ถ้า key นั้นหลุด คนที่ได้ไปก็ทำได้ทุกอย่างเช่นกัน และผู้ใช้ที่สั่ง Docker ได้มีสิทธิ์เทียบเท่า root

SSH มีของดีที่คนไม่ค่อยใช้ ชื่อ **forced command** เขียนนำหน้า key ใน `authorized_keys`

```text
command="/usr/local/bin/ssh-entry",restrict ssh-ed25519 AAAA... ci-deploy
```

- `command="..."` ไม่ว่าคนต่อเข้ามาสั่งอะไร server จะรันไฟล์นี้แทน คำสั่งที่ขอมาถูกวางไว้ในตัวแปร `SSH_ORIGINAL_COMMAND`
- `restrict` ปิดความสามารถอื่นทั้งหมด เช่น เปิด terminal หรือทำ tunnel

[`ssh-entry.sh`](../../labs/cicd/server/ssh-entry.sh) ตรวจแล้วยอมเฉพาะรูปแบบเดียว

```bash
read -r action tag extra <<< "${SSH_ORIGINAL_COMMAND:-}"
if [[ "$action" != deploy || -n "$extra" || ! "$tag" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$ ]]; then
  echo "ไม่อนุญาต: ใช้ได้เฉพาะ  deploy <tag>" >&2
  exit 2
fi
exec /opt/demo/deploy.sh "$(< /opt/demo/image)" "$tag"
```

ลองโจมตีด้วย key จริง

| ส่งไป | ผล |
|---|---|
| `id` | ไม่อนุญาต |
| `deploy v2; id` | ไม่อนุญาต |
| `deploy $(id)` | ไม่อนุญาต |
| ไม่ส่งอะไร (ขอ shell) | ไม่อนุญาต |
| `deploy v1` | ได้ |

แถวสุดท้ายคือความเสียหายสูงสุดที่เหลืออยู่: คนที่ได้ key ไปย้อนเวอร์ชันเราได้ แต่เอา image จากที่อื่นมารันไม่ได้ เพราะชื่อ image อยู่ในไฟล์บน server ไม่ได้รับจากข้างนอก

## 6. ให้ pipeline เป็นคน deploy

เพิ่ม job นี้ต่อจาก `publish` ใน `release.yml`

```yaml
  deploy:
    needs: publish
    runs-on: ubuntu-latest
    timeout-minutes: 10
    environment: production
    concurrency:
      group: deploy-production
      cancel-in-progress: false
    steps:
      - name: Deploy over SSH
        env:
          TAG: ${{ github.sha }}
          SSH_KEY: ${{ secrets.DEPLOY_SSH_KEY }}
          SSH_TARGET: ${{ vars.DEPLOY_TARGET }}
          KNOWN_HOSTS: ${{ vars.DEPLOY_KNOWN_HOSTS }}
        run: |
          install -m 700 -d ~/.ssh
          echo "$KNOWN_HOSTS" >> ~/.ssh/known_hosts
          install -m 600 /dev/null ~/.ssh/deploy_key
          echo "$SSH_KEY" > ~/.ssh/deploy_key
          ssh -i ~/.ssh/deploy_key -o IdentitiesOnly=yes "$SSH_TARGET" "deploy $TAG"
```

| ส่วน | ความหมาย |
|---|---|
| `environment: production` | ใช้กฎและ secret ของปลายทางนี้ |
| `concurrency` | deploy ทีละครั้ง และไม่ตัดกลางคัน |
| `SSH_TARGET` | เช่น `ssh://deploy@203.0.113.10:22` เปลี่ยน server ไม่ต้องแก้ไฟล์ |
| `install -m 600 /dev/null` | สร้างไฟล์ว่างที่คนอื่นอ่านไม่ได้ **ก่อน** เขียน key ลงไป |
| `KNOWN_HOSTS` | ลายนิ้วมือของ server |

job นี้ไม่มี `checkout` เพราะไม่ต้องใช้โค้ดเลย ยิ่งรันของน้อยขณะถือ key ยิ่งดี

> **อย่าใช้ `StrictHostKeyChecking=no`** ที่พบในตัวอย่างจำนวนมาก มันแปลว่า "ใครตอบมาก็เชื่อ" คนที่ดักกลางทางปลอมเป็น server ของเราแล้วรับคำสั่งไปได้

### เตรียม server จริง

- [ ] ติดตั้ง Docker และสร้างผู้ใช้ `deploy` แยกต่างหาก
- [ ] วาง `compose.yaml`, `deploy.sh` ที่ `/opt/demo`, ไฟล์ `/opt/demo/image` ที่มีชื่อ image และ `ssh-entry`
- [ ] สร้าง SSH key ใหม่สำหรับ CI โดยเฉพาะ: `ssh-keygen -t ed25519 -N "" -f ci_deploy`
- [ ] ใส่ public key พร้อม `command="...",restrict` ใน `authorized_keys`
- [ ] ใส่ private key ใน **environment secret** ไม่ใช่ repository secret
- [ ] เอา host key จาก **ตัว server เอง** (`cat /etc/ssh/ssh_host_ed25519_key.pub`) ไม่ใช่จาก `ssh-keyscan` อย่างเดียว เพราะคำสั่งหลังถามผ่าน network ที่เรากำลังจะป้องกันพอดี
- [ ] ปิดการ login ด้วยรหัสผ่าน
- [ ] image เป็น private ให้ `docker login ghcr.io` บน server ด้วย token ที่อ่านได้อย่างเดียว

## 7. ให้คนอนุมัติ

ที่ **Settings → Environments → production** ตั้ง **Required reviewers** job จะหยุดรอจนมีคนกด และ **secret ของ environment จะยังไม่ถูกส่งให้** จนกว่าจะผ่าน

- ใส่ได้ถึง 6 คนหรือทีม ต้องการแค่คนเดียวอนุมัติ
- เปิด **Prevent self-review** เพื่อไม่ให้คนกดปล่อยอนุมัติงานตัวเอง
- จำกัด **Deployment branches** ให้เหลือ `main` ไม่อย่างนั้นใครที่ push ได้ก็เขียน workflow บน branch ตัวเองมาเรียก secret ได้
- ไม่มีใครกดภายใน 30 วัน ถือว่าล้มเหลว
- แผน Free, Pro และ Team ใช้ required reviewers ได้เฉพาะ repo สาธารณะ

ขั้นอนุมัติมีประโยชน์เมื่อคนกด **ดูอะไรบางอย่าง** ก่อนกด ถ้ากดผ่านทุกครั้งโดยไม่ดู ให้เอาออกแล้วลงทุนกับ test แทน

## 8. Rollback

### แบบที่ 1: อัตโนมัติ

ที่ทำไปแล้ว ใช้เมื่อพังทันทีและ healthcheck จับได้

### แบบที่ 2: คนสั่ง

ระบบ healthy แต่ผู้ใช้แจ้งว่าคิดเงินผิด ต้องมีปุ่มที่กดได้โดยไม่ต้องคิด

```yaml
name: rollback
on:
  workflow_dispatch:
    inputs:
      tag:
        description: commit SHA ที่จะกลับไป
        required: true
```

ส่วน job เหมือน `deploy` ข้างบน เปลี่ยนแค่ `TAG: ${{ inputs.tag }}` เพราะ **rollback คือการ deploy เวอร์ชันเก่า** ใช้เส้นทางเดิมที่พิสูจน์แล้ว ไม่ต้องมี script แยกที่ไม่เคยมีใครลอง ตั้ง `concurrency` กลุ่มเดียวกันด้วย

ซ้อมกดอย่างน้อยหนึ่งครั้งก่อนวันที่ต้องใช้จริง

### แบบที่ 3: แก้ไปข้างหน้า

`git revert` แล้วให้ pipeline ปล่อยใหม่ ช้ากว่าแต่โค้ดกับของที่รันตรงกัน ทำตามหลังแบบที่ 2 เสมอ ไม่อย่างนั้น merge ครั้งถัดไปจะพาบั๊กเดิมกลับขึ้นไป

### Database ย้อนไม่ได้ง่าย ๆ

ย้อน image ใช้ไม่กี่วินาที แต่ถ้าเวอร์ชันใหม่ลบ column ไปแล้ว เวอร์ชันเก่าจะพัง หลักคือ **เวอร์ชันก่อนหน้าต้องใช้กับโครงสร้างใหม่ได้เสมอ** โดยแบ่งเป็นหลายครั้ง

| ครั้งที่ | ทำอะไร | ย้อนได้ไหม |
|---|---|---|
| 1 | เพิ่ม column ใหม่ โค้ดเก่าไม่สนใจ | ได้ |
| 2 | โค้ดใหม่เขียนทั้งสองที่ ย้ายข้อมูลเก่า | ได้ |
| 3 | โค้ดอ่านจากที่ใหม่อย่างเดียว | ได้ |
| 4 | ลบ column เก่า เมื่อมั่นใจว่าไม่ย้อนแล้ว | ไม่ได้ |

เรียกว่า **expand and contract** ทำจริงพร้อมนับความผิดพลาดใน[ตอน 9.5](../gitops/5-database.md)

## 9. วิธี deploy แบบอื่น

| วิธี | แนวคิด | แลกกับ | เรียนต่อ |
|---|---|---|---|
| Recreate | ปิดเก่าเปิดใหม่ (ที่เราทำ) | ล่มสั้น ๆ | – |
| Rolling | เปลี่ยนทีละส่วน | สองเวอร์ชันอยู่พร้อมกัน | บท 8 |
| Blue-green | เปิดชุดใหม่คู่กันแล้วสลับ | เครื่องสองเท่าชั่วคราว | บท 9 |
| Canary | ให้ผู้ใช้ส่วนน้อยลองก่อน | ต้องมี metric ที่ดี | บท 9 |
| GitOps | ปลายทางมาดึงเอง CI ไม่ต้องถือ key | ต้องมีตัวเฝ้า | บท 9 |

## 10. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- **รันจริง:** ทุกอย่างในหัวข้อ 3–5 ทั้งในเครื่องและใน [`cd-lab`](../../.github/workflows/cd-lab.yml) บน GitHub ซึ่งรัน **ขั้น Deploy over SSH แบบเดียวกับหัวข้อ 6** ไปยัง server จำลองด้วย
- **ยังไม่ได้รัน:** server จริงบนอินเทอร์เน็ต, การอนุมัติผ่าน environment และ workflow `rollback` เขียนตามเอกสาร

## แบบฝึก

1. ทำหัวข้อ 3 และ 4 ให้ครบ จดเวลาและเวอร์ชันหลังแต่ละขั้น
2. ระหว่างปล่อยเวอร์ชันเสีย เปิดอีก terminal นับช่วงที่เข้าไม่ได้

   ```bash
   docker compose exec -T server sh -c 'while true; do curl -s -m 1 -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8080/healthz; sleep 0.25; done'
   ```

3. ใช้ key จาก `keys/deploy_key` ลองสั่งอย่างอื่นนอกจาก deploy หาทางเลี่ยงให้ได้ ถ้าได้ช่องโหว่อยู่ตรงไหน
4. เขียนเพิ่ม: หลัง deploy ให้รัน `smoke-test.sh` และย้อนกลับถ้าไม่ผ่าน ทดสอบด้วยเวอร์ชันที่ healthy แต่สร้างลิงก์ไม่ได้
5. **ทำให้พัง:** deploy tag ที่ไม่มี แล้วตรวจว่าระบบยังเป็นเวอร์ชันเดิม
6. **ทำให้พัง:** แก้หนึ่งตัวอักษรใน `keys/known_hosts` แล้วปล่อยใหม่
7. **โจทย์ซ่อม:** ทีมเขียน `.deployed` ก่อนเรียก `start` ปล่อย v3 ที่พังสองครั้งติดกัน จะเกิดอะไรขึ้นในครั้งที่สอง

<details><summary>แนวตอบข้อ 7</summary>

ครั้งแรก `.deployed` ถูกเขียนเป็น v3 แม้จะพัง ตัวแปร `previous` อ่านไว้ก่อนแล้วจึงย้อนกลับไป v2 ได้ ครั้งที่สองอ่านได้ว่าเวอร์ชันก่อนหน้าคือ v3 จึง "ย้อนกลับ" ไปหาตัวที่พัง แล้วระบบล่มค้าง
</details>

## เช็กความเข้าใจ

1. ทำไมต้องบันทึก `.deployed` หลังสำเร็จเท่านั้น
2. ระบบย้อนกลับสำเร็จแล้ว ทำไม script ยังคืนค่าล้มเหลว
3. key ของ CI หลุด แบบมี forced command กับไม่มี ต่างกันอย่างไร
4. ทำไมใส่ key ใน environment secret แทน repository secret
5. ทำไม rollback ควรใช้เส้นทางเดียวกับ deploy

<details><summary>เฉลย</summary>

1. ถ้าบันทึกก่อนแล้วเวอร์ชันนั้นพัง รอบหน้าจะย้อนไปหาตัวที่พัง
2. เวอร์ชันที่ตั้งใจปล่อยยังไม่ได้ขึ้น ทีมต้องรู้และไปแก้
3. มี: ทำได้แค่สลับเวอร์ชันของ image เดิม ไม่มี: คุม server ได้ทั้งเครื่อง
4. ต้องผ่านกฎของ environment ก่อน เช่น branch และผู้อนุมัติ ส่วน repository secret ทุก workflow หยิบได้
5. ใช้ทุกวันจึงรู้ว่าทำงาน script ที่ใช้เฉพาะตอนฉุกเฉินมักพังตอนฉุกเฉิน
</details>

## อ่านต่อ

- [Deployments and environments](https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments)
- [OpenSSH: authorized_keys](https://man.openbsd.org/sshd#AUTHORIZED_KEYS_FILE_FORMAT)

[← 5.5](5-build-publish.md) · [ถัดไป: 5.7 ความปลอดภัยของ pipeline →](7-security.md)
