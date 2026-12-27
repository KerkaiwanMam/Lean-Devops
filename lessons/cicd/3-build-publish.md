# 5.3 สร้างและเผยแพร่ image

**จบตอนนี้ทำได้:** ทุกครั้งที่ merge เข้า `main` จะมี image ที่ทดสอบแล้วรออยู่ใน registry

## ลำดับที่ถูกต้อง

```mermaid
flowchart LR
  A[Build] --> B[เปิดพร้อม Redis] --> C[Smoke test] --> D[Login] --> E[Push]
```

**ทดสอบก่อน push** ของใน registry จึงเป็นของที่ผ่านแล้วเสมอ และ login ให้ช้าที่สุดเท่าที่ทำได้ ขั้นที่ไม่ต้องใช้สิทธิ์จะได้ไม่ถือสิทธิ์

## Workflow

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
| `packages: write` | สิทธิ์ push image ให้ **เฉพาะ job นี้** |
| `TAG: ${{ github.sha }}` | `compose.yaml` ใช้ `${TAG}` เป็นทั้ง tag และเลขเวอร์ชันใน `/version` |
| `>> "$GITHUB_ENV"` | ตั้งตัวแปรให้ทุก step **ถัดไป** ใน job เดียวกัน |
| `${...,,}` | แปลงเป็นตัวพิมพ์เล็ก เพราะชื่อ image ห้ามมีตัวพิมพ์ใหญ่ |
| `secrets.GITHUB_TOKEN` | GitHub สร้างให้เอง ไม่ต้องตั้งค่า |

ตรวจผลที่หน้า profile ของคุณ แท็บ **Packages** image แรกจะเป็น private ถ้าอยากให้ใครก็ pull ได้ ต้องเปลี่ยน visibility เอง

## ทำให้เร็วขึ้น

ทำตามลำดับนี้ เพราะข้อแรก ๆ ได้ผลมากและเสี่ยงน้อย

1. **เรียง Dockerfile ให้ใช้ cache ได้** (ตอน 4.2)
2. **Cache dependency** เช่น `cache: pip`
3. **แยก job ที่ไม่ขึ้นต่อกันให้ทำพร้อมกัน** เช่น lint กับ test
4. **เก็บ layer cache ข้ามรอบ** runner เป็นเครื่องใหม่ทุกครั้ง layer cache จึงว่างเสมอ ทำได้ด้วย [cache ของ Buildx](https://docs.docker.com/build/ci/github-actions/cache/) ซึ่งต้องเพิ่ม action ของ Docker อีก 2–3 ตัว จึงควรทำเมื่อ build ช้าจริง

วัดเวลาก่อนและหลังทุกครั้ง ถ้าไม่เร็วขึ้นให้เอาออก

## วางแผนเรื่อง tag

- **commit SHA** ใส่ทุกครั้ง ใช้ตอน deploy
- **เวอร์ชัน** เช่น `1.4.0` ใส่เพิ่มเมื่อปล่อยให้คนอื่นใช้
- อย่าเขียนทับ tag เดิมด้วยเนื้อหาใหม่

image จะสะสมเรื่อย ๆ เมื่อใช้ไปสักพัก ให้ตั้งกฎลบตัวเก่า แต่เก็บเวอร์ชันที่ยังใช้อยู่และเวอร์ชันสำหรับย้อนกลับไว้

## Lab

1. เพิ่ม workflow นี้ใน repo ของตัวเอง merge แล้วหา image ใน Packages
2. `docker pull` image นั้นลงเครื่อง รัน แล้วเทียบ `/version` กับ commit SHA บน GitHub ต้องตรงกัน
3. จดเวลา pipeline ลองทำให้เร็วขึ้นหนึ่งวิธี แล้วเทียบ
4. **ทำให้พัง:** ลบ `packages: write` แล้วอ่าน error ตอน push
5. **ทำให้พัง:** ลบ `,,` ออกโดยที่ชื่อบัญชีมีตัวพิมพ์ใหญ่

## เช็กความเข้าใจ

1. ทำไม smoke test ต้องอยู่ก่อน push
2. ทำไม `packages: write` อยู่ใน job ไม่ใช่ระดับบนสุดของไฟล์
3. `$GITHUB_ENV` กับ `$GITHUB_OUTPUT` ต่างกันอย่างไร

<details><summary>เฉลย</summary>

1. เพื่อไม่ให้ image ที่ใช้ไม่ได้ไปอยู่ใน registry ให้ใครหยิบไปใช้
2. ให้สิทธิ์เฉพาะ job ที่ต้องใช้ job อื่นยังอ่านได้อย่างเดียว
3. `GITHUB_ENV` ตั้งตัวแปรให้ step ถัดไปใน job เดียวกัน ส่วน `GITHUB_OUTPUT` ตั้งผลลัพธ์ของ step ที่ส่งข้าม job ได้
</details>

[← 5.2](2-github-actions.md) · [ถัดไป: 5.4 Deploy และ rollback →](4-deploy.md)
