# บทที่ 5: CI/CD

**เป้าหมาย:** ทุกการเปลี่ยนแปลงถูกทดสอบและกลายเป็น image ที่พร้อม deploy โดยไม่มีคนทำมือ

## 5.1 แยกคำให้ชัด

| คำ | ความหมาย |
|---|---|
| Continuous Integration | รวมโค้ดเข้า `main` บ่อย ๆ และทดสอบอัตโนมัติทุกครั้ง |
| Continuous Delivery | ทุก build ที่ผ่าน **พร้อม** ขึ้น production คนเป็นผู้กดปล่อย |
| Continuous Deployment | ทุก build ที่ผ่าน **ขึ้น** production เอง |

มี pipeline ไม่ได้แปลว่ามี CI ถ้า branch อยู่นานเป็นเดือน ก็ยังไม่ใช่การ integrate อย่างต่อเนื่อง

## 5.2 หลักออกแบบ pipeline

1. **เร็วก่อนช้า** lint → unit test → build → integration test ให้รู้ผลเร็วที่สุด
2. **Build ครั้งเดียว** แล้วนำ image เดิมไปทุก environment ต่างกันแค่ config
3. **ติดป้ายด้วย commit SHA** ไม่ใช้ `latest` เพื่อย้อนรู้ว่าอะไรรันอยู่
4. **Pipeline แดงคืองานด่วน** ถ้าปล่อยแดงค้างไว้ ทีมจะเลิกเชื่อ
5. **Test ที่ผลไม่แน่นอนต้องแก้ที่สาเหตุ** อย่ากดรันซ้ำจนเขียว

## 5.3 GitHub Actions

โครงสร้าง: **event** ทำให้ **workflow** ทำงาน → workflow มีหลาย **job** (รันขนานกันถ้าไม่ใส่ `needs`) → job มีหลาย **step** และรันบน **runner**

```yaml
name: ci
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  test:
    runs-on: ubuntu-latest
    timeout-minutes: 10
    steps:
      - uses: actions/checkout@<FULL_COMMIT_SHA>
      - uses: actions/setup-python@<FULL_COMMIT_SHA>
        with:
          python-version: "3.13"
          cache: pip
      - run: pip install -r requirements.txt pytest ruff
      - run: ruff check .
      - run: pytest -q

  image:
    needs: test
    if: github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    timeout-minutes: 15
    permissions:
      contents: read
      packages: write
    env:
      IMAGE: ghcr.io/OWNER/demo
    steps:
      - uses: actions/checkout@<FULL_COMMIT_SHA>
      - name: Login
        env:
          TOKEN: ${{ secrets.GITHUB_TOKEN }}
        run: echo "$TOKEN" | docker login ghcr.io -u "$GITHUB_ACTOR" --password-stdin
      - run: docker build -t "$IMAGE:$GITHUB_SHA" .
      - run: docker push "$IMAGE:$GITHUB_SHA"
```

ก่อนใช้ ให้แทน `<FULL_COMMIT_SHA>` ด้วย SHA เต็มจากหน้า release ของ action นั้น และแทน `OWNER` ด้วยชื่อบัญชีตัวพิมพ์เล็ก

## 5.4 ความปลอดภัยที่ต้องทำตั้งแต่วันแรก

จาก [GitHub: Secure use reference](https://docs.github.com/en/actions/reference/security/secure-use):

- **Pin action ด้วย commit SHA เต็ม** tag อย่าง `@v4` ถูกย้ายให้ชี้โค้ดอันตรายได้โดยที่ไฟล์ของเราไม่เปลี่ยน
- **ให้สิทธิ์ `GITHUB_TOKEN` น้อยที่สุด** เริ่มที่ `contents: read` แล้วเพิ่มเฉพาะ job ที่ต้องใช้
- **ใช้ OIDC แทน cloud key ระยะยาว** workflow จะขอ token อายุสั้นจาก cloud ด้วย `id-token: write` และฝั่ง cloud ต้องจำกัดว่า repo กับ branch ไหนขอได้ ([OIDC](https://docs.github.com/en/actions/concepts/security/openid-connect))
- **เลี่ยง `pull_request_target`** เพราะรันด้วยสิทธิ์สูง ใช้เมื่อจำเป็นจริงเท่านั้น
- อย่าใส่ค่าจากผู้ใช้ เช่นชื่อ PR ลงใน `run:` ตรง ๆ ให้ส่งผ่าน `env:`

## Lab

1. ใส่ workflow ข้างต้นให้แอป `demo` แล้วเปิด branch protection ให้ต้องผ่าน job `test`
2. ตรวจไฟล์ด้วย [actionlint](https://github.com/rhysd/actionlint)
3. จับเวลา pipeline แล้วลดให้ได้โดยไม่ตัด test
4. **ทำให้พัง:** เปิด PR ที่ test ไม่ผ่าน ต้อง merge ไม่ได้ และเอา `packages: write` ออกแล้วอ่าน error ว่าบอกอะไร

**ผ่านเมื่อ** merge แล้วมี image ใหม่ที่ tag ตรงกับ commit SHA

## เช็กความเข้าใจ

1. Continuous Delivery กับ Continuous Deployment ต่างกันตรงไหน
2. ทำไมไม่ควร build image ใหม่แยกสำหรับ staging และ production
3. OIDC ดีกว่าเก็บ access key ใน secret อย่างไร

<details><summary>เฉลย</summary>

1. Delivery พร้อมปล่อยแต่คนตัดสินใจ ส่วน Deployment ปล่อยเองทันทีที่ผ่าน
2. สิ่งที่ทดสอบอาจไม่ใช่สิ่งที่ขึ้นจริง เพราะ dependency อาจเปลี่ยนระหว่างสอง build
3. ไม่มี key ค้างให้หลุด token หมดอายุเอง และจำกัดได้ตาม repo กับ branch
</details>

## แหล่งเรียน

- [Understanding GitHub Actions](https://docs.github.com/en/actions/get-started/understand-github-actions)
- [DORA: Continuous integration](https://dora.dev/capabilities/continuous-integration/) และ [Continuous delivery](https://dora.dev/capabilities/continuous-delivery/)

[← ก่อนหน้า](04-containers.md) · [ถัดไป: Cloud →](06-cloud.md)
