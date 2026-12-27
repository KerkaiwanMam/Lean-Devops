# 5.4 Deploy และ rollback

**จบตอนนี้ทำได้:** นำเวอร์ชันใหม่ขึ้นเครื่องปลายทาง ตรวจว่าใช้ได้ และย้อนกลับเองเมื่อพัง

## Deploy ที่ดีตอบ 4 คำถาม

1. กำลังขึ้น **เวอร์ชันไหน** → commit SHA
2. รู้ได้อย่างไรว่า **ใช้ได้** → healthcheck และ smoke test
3. ถ้าใช้ไม่ได้ **ทำอะไร** → กลับไปเวอร์ชันก่อนหน้า
4. ถ้า **กดซ้ำ** จะเป็นอะไรไหม → ไม่ ต้องได้ผลเหมือนเดิม (idempotent)

## Script ที่ใช้ได้จริง

[`labs/demo/deploy.sh`](../../labs/demo/deploy.sh) ทำครบทั้ง 4 ข้อ ส่วนหลักคือ

```bash
docker compose pull --quiet app

if start; then
  echo "${IMAGE} ${TAG}" > .deployed
  echo "สำเร็จ: ${IMAGE}:${TAG}"
  exit 0
fi
```

- `start` คือ `docker compose up --detach --no-build --wait` รอจน healthcheck ผ่าน ถ้าไม่ผ่านจะคืนค่าล้มเหลว
- `.deployed` จำเวอร์ชันล่าสุดที่ **ใช้ได้จริง** บันทึกหลังสำเร็จเท่านั้น
- ถ้า pull ไม่ได้ เช่น tag ผิด script หยุดทันทีโดย **ไม่แตะตัวที่รันอยู่**
- ถ้าล้มเหลว จะแสดง log แล้วเปิดเวอร์ชันเดิม และ **คืน exit code 1** pipeline จึงขึ้นสีแดง แม้ระบบกลับมาปกติแล้ว

ลองในเครื่องได้เลยด้วย registry จำลอง

```bash
cd labs/demo
docker run -d --name registry -p 127.0.0.1:5000:5000 registry:2

for v in v1 v2; do
  docker build --build-arg APP_VERSION=$v -t localhost:5000/demo:$v .
  docker push localhost:5000/demo:$v
done
printf 'FROM localhost:5000/demo:v1\nCMD ["false"]\n' | docker build -t localhost:5000/demo:bad -
docker push localhost:5000/demo:bad

./deploy.sh localhost:5000/demo v1
curl http://localhost:8080/version
./deploy.sh localhost:5000/demo v2
./deploy.sh localhost:5000/demo bad     # ต้องล้มเหลวและกลับไป v2
curl http://localhost:8080/version
```

**ข้อจำกัดที่ต้องรู้:** Compose ปิดตัวเก่าก่อนเปิดตัวใหม่ จึงมีช่วงที่เข้าไม่ได้ไม่กี่วินาที และนานกว่านั้นเมื่อต้อง rollback ถ้ายอมรับไม่ได้ ต้องมีหลาย container หลัง load balancer ซึ่ง Kubernetes ทำให้ (บท 8)

## ให้ pipeline เป็นคน deploy

เพิ่ม job นี้ต่อจาก `publish` ใน `release.yml` ต้องมี server ที่ GitHub เข้าถึงได้ทาง SSH ถ้ายังไม่มี ให้รัน `deploy.sh` บนเครื่องตัวเองไปก่อน แล้วกลับมาทำหลังบท 6

```yaml
  deploy:
    needs: publish
    runs-on: ubuntu-latest
    timeout-minutes: 10
    environment: production
    concurrency:
      group: deploy-production
      cancel-in-progress: false
    env:
      TAG: ${{ github.sha }}
      SSH_KEY: ${{ secrets.DEPLOY_SSH_KEY }}
      SSH_HOST: ${{ vars.DEPLOY_HOST }}
      KNOWN_HOSTS: ${{ vars.DEPLOY_KNOWN_HOSTS }}
    steps:
      - name: Deploy over SSH
        run: |
          install -m 700 -d ~/.ssh
          echo "$KNOWN_HOSTS" > ~/.ssh/known_hosts
          install -m 600 /dev/null ~/.ssh/deploy_key
          echo "$SSH_KEY" > ~/.ssh/deploy_key
          ssh -i ~/.ssh/deploy_key "deploy@$SSH_HOST" \
            "/opt/demo/deploy.sh ghcr.io/${GITHUB_REPOSITORY_OWNER,,}/demo $TAG"
```

| ส่วน | ความหมาย |
|---|---|
| `environment: production` | ใช้กฎและ secret ของปลายทางนี้ |
| `cancel-in-progress: false` | deploy ทีละครั้ง และไม่ตัดกลางคัน |
| `KNOWN_HOSTS` | ลายนิ้วมือของ server ใช้ยืนยันว่าต่อถูกเครื่อง **อย่าปิดการตรวจด้วย `StrictHostKeyChecking=no`** |

**เตรียม server**

- [ ] ติดตั้ง Docker และสร้างผู้ใช้ `deploy` แยกต่างหาก ผู้ใช้ที่สั่ง Docker ได้มีสิทธิ์เทียบเท่า root จึงใช้ key นี้กับงานนี้เท่านั้น
- [ ] วาง `compose.yaml` และ `deploy.sh` ที่ `/opt/demo`
- [ ] สร้าง SSH key ใหม่สำหรับ CI โดยเฉพาะ ใส่ส่วนลับใน secret ของ environment
- [ ] รัน `ssh-keyscan <host>` แล้ว **เทียบ fingerprint กับที่เห็นบน server** ก่อนใส่ใน variable
- [ ] ถ้า image เป็น private ให้ `docker login ghcr.io` บน server ด้วย token ที่อ่านได้อย่างเดียว (`read:packages`)

## ให้คนอนุมัติก่อนขึ้นจริง

ที่ **Settings → Environments → production** ตั้ง **Required reviewers** job จะหยุดรอจนมีคนกดอนุมัติ และ secret ของ environment จะยังไม่ถูกส่งให้จนกว่าจะผ่าน แผน Free, Pro และ Team ใช้ความสามารถนี้ได้เฉพาะ repo สาธารณะ ([GitHub](https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments))

มีขั้นนี้คือ Continuous **Delivery** ถ้าเอาออกก็คือ Continuous **Deployment**

## Rollback กับ database

ย้อน image ง่าย แต่ย้อน database ยาก ถ้าเวอร์ชันใหม่ลบ column ไปแล้ว เวอร์ชันเก่าจะพัง หลักคือ **เวอร์ชันก่อนหน้าต้องใช้กับโครงสร้างใหม่ได้เสมอ** วิธีทำอยู่ใน [บท 9](../09-gitops.md#94-วิธีปล่อยเวอร์ชัน)

## วิธี deploy แบบอื่น

| วิธี | แนวคิด | เรียนต่อ |
|---|---|---|
| Rolling | เปลี่ยนทีละส่วน | บท 8 |
| Blue-green | เปิดชุดใหม่คู่กันแล้วสลับ | บท 9 |
| Canary | ให้ผู้ใช้ส่วนน้อยลองก่อน | บท 9 |
| GitOps | เครื่องปลายทางมาดึงเอง CI ไม่ต้องถือ key | บท 9 |

## Lab

1. ทำชุดคำสั่งในหัวข้อ "Script ที่ใช้ได้จริง" ให้ครบ
2. ระหว่าง deploy เวอร์ชันเสีย เปิดอีก terminal ยิง request ทุกครึ่งวินาที แล้วนับว่าเข้าไม่ได้กี่วินาที

   ```bash
   while true; do curl -s -m 1 -o /dev/null -w '%{http_code}\n' http://localhost:8080/healthz; sleep 0.5; done
   ```

3. รัน `./deploy.sh localhost:5000/demo v2` ซ้ำสองครั้ง เกิดอะไรขึ้น
4. **ทำให้พัง:** deploy tag ที่ไม่มีอยู่จริง แล้วตรวจว่าระบบยังทำงานเวอร์ชันเดิม
5. เขียนเพิ่ม: หลัง deploy ให้รัน `smoke-test.sh` และย้อนกลับถ้าไม่ผ่าน

## เช็กความเข้าใจ

1. ทำไมต้องบันทึก `.deployed` หลังสำเร็จเท่านั้น
2. ระบบย้อนกลับสำเร็จแล้ว ทำไม script ยังคืนค่าล้มเหลว
3. healthcheck ผ่าน แปลว่าแอปใช้งานได้แน่นอนไหม

<details><summary>เฉลย</summary>

1. ถ้าบันทึกก่อน แล้วเวอร์ชันนั้นพัง รอบหน้าจะย้อนกลับไปหาตัวที่พัง
2. เวอร์ชันที่ตั้งใจปล่อยยังไม่ได้ขึ้น ทีมต้องรู้และไปแก้
3. ไม่ `/healthz` บอกแค่ว่าแอปตอบได้ ไม่ได้ตรวจ Redis จึงควรมี smoke test เพิ่ม (Lab ข้อ 5)
</details>

[← 5.3](3-build-publish.md) · [ถัดไป: 5.5 แก้ปัญหาและความปลอดภัย →](5-debug-security.md)
