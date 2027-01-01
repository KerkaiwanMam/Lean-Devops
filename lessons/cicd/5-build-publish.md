# 5.5 สร้างและเผยแพร่ image

**จบตอนนี้ทำได้:** ทุกครั้งที่ merge เข้า `main` จะมี image ที่ทดสอบแล้วรออยู่ใน registry ตามรอยกลับไปหาโค้ดได้ และรู้ว่าเมื่อไรควรใช้ cache กับ Buildx

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [5.3](3-actions.md), [4.6](../docker/6-advanced-build.md), [4.7](../docker/7-registry-security.md)

## 1. ลำดับที่ถูกต้อง

```mermaid
flowchart LR
  A[Build] --> B[เปิดพร้อม Redis] --> C[Smoke test] --> D[Login] --> E[Push]
```

หลายตัวอย่างบนอินเทอร์เน็ต build แล้ว push ในขั้นเดียว สั้นดี แต่แปลว่าของที่ยังไม่ได้เปิดดูเลยเข้าไปอยู่ใน registry ให้ใครก็หยิบไปใช้

หลักสองข้อ

1. **ทดสอบก่อน push** ของใน registry จึงเป็นของที่ผ่านแล้วเสมอ
2. **Login ให้ช้าที่สุด** ก่อนถึงขั้นนั้น โค้ดที่รันยังไม่มีสิทธิ์เขียน registry ถ้า dependency ตัวหนึ่งมีโค้ดร้ายแฝงมา มันจะทำอะไรได้น้อยลง

## 2. Workflow

สร้าง `.github/workflows/release.yml` ใน repo ของตัวเอง ตัวอย่างนี้ใช้โครงโฟลเดอร์ของ repo นี้ ถ้าแอปอยู่ที่ root ให้ลบ `defaults` ออก

```yaml
name: release

on:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  publish:
    runs-on: ubuntu-latest
    timeout-minutes: 15
    permissions:
      contents: read
      packages: write
    defaults:
      run:
        working-directory: labs/demo
    env:
      TAG: ${{ github.sha }}
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - name: Set image name
        run: echo "IMAGE=ghcr.io/${GITHUB_REPOSITORY_OWNER,,}/demo" >> "$GITHUB_ENV"
      - run: docker compose build app
      - run: docker compose up --detach --wait --wait-timeout 60
      - run: ./smoke-test.sh
      - name: Login to GHCR
        env:
          TOKEN: ${{ secrets.GITHUB_TOKEN }}
        run: echo "$TOKEN" | docker login ghcr.io -u "$GITHUB_ACTOR" --password-stdin
      - run: docker compose push app
```

| ส่วน | ความหมาย |
|---|---|
| `branches: [main]` | เผยแพร่เฉพาะโค้ดที่ merge แล้ว |
| `packages: write` | สิทธิ์ push image ให้ **เฉพาะ job นี้** เมื่อเขียน `permissions` ใน job ค่าระดับบนถูกแทนทั้งก้อน จึงต้องเขียน `contents: read` ซ้ำ |
| `TAG: ${{ github.sha }}` | `compose.yaml` ใช้ `${TAG}` เป็นทั้ง tag และเลขใน `/version` |
| `${...,,}` | แปลงเป็นตัวพิมพ์เล็ก ชื่อ image ห้ามมีตัวพิมพ์ใหญ่ |
| `secrets.GITHUB_TOKEN` | GitHub สร้างให้ทุก job หมดอายุเมื่อ job จบ ไม่ต้องตั้งค่าเอง |
| `--password-stdin` | รหัสไม่ไปโผล่ในรายการ process |

**สังเกตว่า build เกิดครั้งเดียว** `compose push` ส่งตัวเดียวกับที่ `compose up` เปิดทดสอบ ไม่มีการ build ซ้ำระหว่างทาง

### GHCR

GitHub Container Registry (`ghcr.io`) คือที่เก็บ image ของ GitHub หลัง push ครั้งแรก ดูได้ที่หน้า profile แท็บ **Packages**

- image แรกเป็น **private** เสมอ แม้ repo จะเป็นสาธารณะ ต้องเปลี่ยนเองถ้าต้องการให้ใครก็ pull ได้
- ถ้าเคย push ชื่อเดียวกันด้วยมือมาก่อน package จะไม่ผูกกับ repo และ workflow จะได้ 403 ให้ไปที่ Package settings → **Manage Actions access** แล้วเพิ่ม repo

### เมื่อสิทธิ์ไม่พอ

เราลอง push โดยไม่ให้ `packages: write` ผลจริง

```console
Login Succeeded
docker.io/library/alpine:3
error from registry: installation not allowed to Create organization package
##[error]Process completed with exit code 1.
```

**Login สำเร็จแต่ push ไม่ได้** คนจึงไปไล่หารหัสผ่านผิดทาง การ login แค่ยืนยันว่าเป็นใคร ส่วนสิทธิ์ถูกตรวจตอนลงมือทำ เห็นข้อความนี้ให้ดู `permissions` ก่อน

## 3. วางแผนเรื่อง tag

| Tag | ใช้ทำอะไร | เปลี่ยนได้ไหม |
|---|---|---|
| commit SHA | **deploy** | ไม่ |
| `1.4.0` | ประกาศเวอร์ชันให้คนอื่น | ไม่ควร |
| `1.4`, `1` | ตามเวอร์ชันย่อยล่าสุด | เปลี่ยนตามที่ตั้งใจ |
| `latest` | ลองเล่นในเครื่อง | เปลี่ยนตลอด ห้ามใช้ deploy |

ปล่อยเวอร์ชันโดยไม่ build ใหม่: เอา image ที่ผ่านแล้วมาติดป้ายเพิ่ม

```bash
docker buildx imagetools create -t ghcr.io/me/demo:1.4.0 ghcr.io/me/demo:<commit-sha>
```

คำสั่งนี้ทำในฝั่ง registry ไม่ได้ดึง image ลงมาเลย digest ของทั้งสอง tag จะตรงกัน ซึ่งพิสูจน์ว่าเป็นของชิ้นเดียวกัน

image สะสมเรื่อย ๆ เมื่อใช้ไปสักพักให้ตั้งกฎลบตัวเก่า แต่เก็บตัวที่ใช้อยู่และตัวที่ต้องใช้ย้อนกลับไว้

## 4. ทำให้เร็วขึ้น

ทำตามลำดับ ข้อแรก ๆ ได้ผลมากและเสี่ยงน้อย

1. **เรียง Dockerfile ให้ใช้ cache ได้** ([ตอน 4.2](../docker/2-build.md))
2. **Cache dependency** เช่น `cache: pip`
3. **แยก job ที่ไม่ขึ้นต่อกัน** ให้ทำพร้อมกัน
4. **เก็บ layer cache ข้ามรอบ** ซึ่งต้องใช้ Buildx

ข้อ 4 จำเป็นเพราะ runner เป็นเครื่องใหม่ทุกครั้ง ชั้นของ image ที่ build ไว้จึงหายหมด Buildx ฝากชั้นเหล่านั้นไว้กับ cache ของ GitHub ได้

```yaml
      - uses: docker/setup-buildx-action@f87e5991a6d7451dcb8d9637bfbc97413f497069 # v4.4.1
      - uses: docker/build-push-action@c3c9e263c25d99ce0380d002d59b67737d91b0dc # v7.4.0
        with:
          context: labs/demo
          load: true
          tags: demo:test
          cache-from: type=gha
          cache-to: type=gha,mode=max
```

- `load: true` เอา image ที่ได้มาไว้ใน Docker ของเครื่อง เพื่อเปิดทดสอบก่อน ถ้าใช้ `push: true` จะข้ามขั้นนั้นไป
- `mode=max` เก็บทุก stage รวมถึง stage ที่ compile

### คุ้มไหม: ตัวเลขจริง

เวลาของขั้น build อย่างเดียว วัดจาก [`actions-lab`](../../.github/workflows/actions-lab.yml)

| แอป | ไม่มี cache | รอบแรกที่เปิด cache | รอบถัดไป |
|---|---|---|---|
| `demo` (Python ลง 4 package) | 11 วินาที | 13 วินาที | 7 วินาที |
| `docker/go` (compile Go) | 18 วินาที | **33 วินาที** | **5 วินาที** |

อ่านตารางนี้ให้ครบ

- **รอบแรกช้ากว่าไม่ใช้** เพราะต้องอัปโหลด cache ของ Go เกือบสองเท่า
- **`demo` ได้กลับมาแค่ 4 วินาที** แลกกับ action เพิ่มสองตัวที่ต้องคอยอัปเดตและไว้ใจ แอปเล็กแบบนี้ไม่คุ้ม
- **Go เร็วขึ้นกว่าสามเท่า** และแอปจริงที่ใหญ่กว่านี้ยิ่งเห็นผล

วัดแบบรอบเดียวต่อช่อง ตัวเลขของคุณจะต่างออกไป บทเรียนคือ **วัดก่อนและหลังทุกครั้ง ไม่เร็วขึ้นให้เอาออก**

ถ้า build หลาย image ใน repo เดียว ต้องตั้ง `scope` แยกกัน เช่น `type=gha,scope=api` ไม่อย่างนั้น cache จะเขียนทับกัน

## 5. ติด metadata

image ที่ไม่มีใครรู้ว่ามาจากไหนเป็นปัญหาในอีกหนึ่งปี ใส่ label มาตรฐานไว้ตอน build

```yaml
      - run: |
          docker build \
            --label org.opencontainers.image.source="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY" \
            --label org.opencontainers.image.revision="$GITHUB_SHA" \
            -t demo:test labs/demo
```

`source` ทำให้ GHCR ผูก package กับ repo ให้เองด้วย ถ้ามีหลาย tag หลายเงื่อนไข ใช้ [docker/metadata-action](https://github.com/docker/metadata-action) สร้างทั้ง tag และ label ให้

## 6. หลายสถาปัตยกรรม

ต้องการทั้ง `amd64` และ `arm64` มีสองวิธี

1. ใช้ QEMU จำลอง เขียนสั้น แต่ compile ช้ากว่าหลายเท่า ([ตัวเลขใน 4.6](../docker/6-advanced-build.md))
2. แยกเป็นสอง job บน runner คนละชนิด (`ubuntu-latest` กับ `ubuntu-24.04-arm`) แล้วรวมเป็น tag เดียวด้วย `imagetools create`

ทำเมื่อมีเครื่องปลายทางเป็น ARM จริง ๆ เท่านั้น

## 7. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- **รันจริง:** build, เปิดพร้อม Redis, smoke test, การถูกปฏิเสธเมื่อไม่มีสิทธิ์ และเวลาของ cache ส่วนการ build → push → deploy ทั้งเส้นรันจริงกับ registry ในเครื่องใน [`cd-lab`](../../.github/workflows/cd-lab.yml) (ตอน 5.6)
- **ยังไม่ได้รัน:** ขั้น push เข้า GHCR ของ `release.yml` เพราะจะสร้าง package สาธารณะในบัญชีจริง ไฟล์ผ่าน `actionlint` แล้ว และหัวข้อ 6 เขียนตามเอกสาร

## แบบฝึก

1. เพิ่ม `release.yml` ใน repo ของตัวเอง merge แล้วหา image ใน Packages
2. `docker pull` image นั้น รัน แล้วเทียบ `/version` กับ commit SHA บน GitHub ต้องตรงกัน
3. ติด tag `1.0.0` ให้ image เดิมด้วย `imagetools create` แล้วเทียบ digest ของสอง tag
4. เปิด layer cache จดเวลาสามรอบ: ไม่มี, รอบแรก, รอบสอง ตัดสินใจว่าจะเก็บไว้ไหม พร้อมเหตุผล
5. **ทำให้พัง:** ลบ `packages: write` แล้วอ่าน error ตอน push เทียบกับหัวข้อ 2
6. **ทำให้พัง:** ลบ `,,` ออกโดยที่ชื่อบัญชีมีตัวพิมพ์ใหญ่
7. **โจทย์ซ่อม:** workflow หนึ่งทดสอบ image ที่ build ด้วย `load: true` แล้วเรียก `build-push-action` อีกครั้งด้วย `push: true` ของที่ push เป็นตัวเดียวกับที่ทดสอบไหม

<details><summary>แนวตอบข้อ 7</summary>

ถ้า cache โดนทุกชั้น ผลจะมาจากชั้นเดิม แต่ไม่มีอะไรรับประกัน cache อาจถูกลบระหว่างทาง แล้ว `apt-get` หรือ base image ให้ของใหม่มา วิธีที่แน่นอนคือ `docker tag` แล้ว `docker push` ตัวที่ทดสอบไปแล้ว
</details>

## เช็กความเข้าใจ

1. ทำไม smoke test ต้องอยู่ก่อน push
2. ทำไม `packages: write` อยู่ใน job ไม่ใช่ระดับบนสุด
3. Login สำเร็จแต่ push ถูกปฏิเสธ ดูอะไรก่อน
4. เปิด layer cache แล้วรอบแรกช้าลง ผิดปกติไหม
5. ทำไมไม่ deploy ด้วย `latest`

<details><summary>เฉลย</summary>

1. ไม่ให้ของที่ใช้ไม่ได้ไปอยู่ใน registry
2. job อื่นจะได้ยังอ่านได้อย่างเดียว
3. `permissions` ของ job แล้วดูว่า package ผูกกับ repo ไหม
4. ไม่ ต้องเสียเวลาอัปโหลด ได้คืนในรอบถัดไป
5. บอกไม่ได้ว่ารันโค้ดชุดไหน และย้อนกลับไม่ได้ เพราะชื่อเดิมชี้ไปที่ของใหม่แล้ว
</details>

## อ่านต่อ

- [Docker: GitHub Actions cache](https://docs.docker.com/build/ci/github-actions/cache/)
- [Working with the Container registry](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry)

[← 5.4](4-testing.md) · [ถัดไป: 5.6 Deploy และ rollback →](6-deploy.md)
