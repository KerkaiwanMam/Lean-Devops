# 5.2 GitHub Actions ทีละบรรทัด

**จบตอนนี้ทำได้:** เขียน workflow ที่ทดสอบโค้ดเองทุก push และอ่าน workflow ของคนอื่นออก

## โครงสร้าง 5 ชั้น

```mermaid
flowchart TB
  E[Event: push] --> W[Workflow: demo-ci.yml]
  W --> J1[Job: test<br/>runner เครื่องที่ 1]
  W --> J2[Job: image<br/>runner เครื่องที่ 2]
  J1 --> S1[Step: checkout] --> S2[Step: pip install] --> S3[Step: pytest]
  J1 -. needs .-> J2
```

- **Event** เหตุการณ์ที่ทำให้เริ่ม เช่น push หรือเปิด PR
- **Workflow** ไฟล์ YAML หนึ่งไฟล์ใน `.github/workflows/`
- **Job** กลุ่มงานบนเครื่องเดียว หลาย job **ทำพร้อมกัน** ถ้าไม่สั่งให้รอ
- **Step** งานย่อย ทำทีละขั้น ใช้ไฟล์ร่วมกันได้เพราะอยู่เครื่องเดียวกัน
- **Runner** เครื่องที่รัน job ได้เครื่องใหม่สะอาดทุก job

**จุดที่พลาดบ่อย:** แต่ละ job อยู่คนละเครื่อง ไฟล์ที่ job แรกสร้าง job ที่สองมองไม่เห็น

repo สาธารณะใช้ runner มาตรฐานของ GitHub ได้ฟรี ส่วน repo ส่วนตัวมีโควตาตามแผน ([GitHub: billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions))

## อ่านไฟล์จริงทีละส่วน

ส่วนต่อไปนี้มาจาก [`demo-ci.yml`](../../.github/workflows/demo-ci.yml) เปิดคู่กันไป

### ชื่อและเงื่อนไขการเริ่ม

```yaml
name: demo-ci

on:
  pull_request:
    paths: ["labs/demo/**", ".github/workflows/demo-ci.yml"]
  push:
    paths: ["labs/demo/**", ".github/workflows/demo-ci.yml"]
```

ทำงานเมื่อเปิดหรือแก้ PR และเมื่อ push โดย `paths` ทำให้ทำเฉพาะเมื่อไฟล์เหล่านี้เปลี่ยน แก้แค่บทเรียนจึงไม่เสียเวลารัน

| Event อื่นที่ใช้บ่อย | เริ่มเมื่อ |
|---|---|
| `workflow_dispatch` | กดปุ่มเองในหน้าเว็บ |
| `schedule` | ตามเวลา เช่น `cron: "0 2 * * *"` เวลาเป็น UTC |
| `push: tags: ["v*"]` | push tag ที่ขึ้นต้นด้วย v |

### สิทธิ์

```yaml
permissions:
  contents: read
```

ทุก job ได้บัตรผ่านชั่วคราวชื่อ `GITHUB_TOKEN` บรรทัดนี้จำกัดให้ **อ่านโค้ดได้อย่างเดียว** เริ่มจากน้อยที่สุด แล้วเพิ่มเฉพาะ job ที่จำเป็น

### กันรันซ้อน

```yaml
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true
```

push สามครั้งติดกันบน branch เดียว รอบเก่าจะถูกยกเลิก เหลือรอบล่าสุด **อย่าใช้ `cancel-in-progress: true` กับงาน deploy** เพราะอาจถูกตัดกลางคัน

### ค่าเริ่มต้นของทุก step

```yaml
defaults:
  run:
    working-directory: labs/demo
```

### Job แรก

```yaml
jobs:
  test:
    runs-on: ubuntu-latest
    timeout-minutes: 10
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - uses: actions/setup-python@6d4fd22b20465ccc0f7354476588e8df7c9ca0e0 # v7.1.0
        with:
          python-version: "3.13"
          cache: pip
          cache-dependency-path: labs/demo/requirements*.txt
      - run: pip install -r requirements-dev.txt
      - run: ruff check .
      - run: pytest -q
```

| ส่วน | ความหมาย |
|---|---|
| `runs-on` | ชนิดของเครื่อง |
| `timeout-minutes` | ตัดเมื่อเกินเวลา กันงานค้าง |
| `uses` | เรียก **action** สำเร็จรูป |
| `with` | ค่าที่ส่งให้ action |
| `run` | รันคำสั่ง shell |
| `actions/checkout` | ดึงโค้ดลงเครื่อง **ถ้าลืม เครื่องจะว่างเปล่า** |
| `persist-credentials: false` | ไม่ทิ้ง token ไว้ในเครื่องหลังดึงโค้ด |
| `@3d3c42e...` | ระบุเวอร์ชันด้วย commit SHA เพราะ tag ถูกย้ายได้ ([เหตุผล](5-debug-security.md#ความปลอดภัย)) |
| `"3.13"` | ใส่เครื่องหมายคำพูดเสมอ เพราะ YAML อ่าน `3.10` เป็นตัวเลข `3.1` |

step ใดคืน exit code ที่ไม่ใช่ 0 job จะหยุดและขึ้นสีแดง

### Job ที่สองรอ job แรก

```yaml
  image:
    needs: test
    runs-on: ubuntu-latest
    env:
      TAG: ${{ github.sha }}
    steps:
      # ...
      - name: Show logs on failure
        if: failure()
        run: docker compose logs --tail 100
```

- `needs: test` เริ่มเมื่อ `test` ผ่านแล้วเท่านั้น
- `if: failure()` ทำเฉพาะเมื่อขั้นก่อนหน้าพัง ใส่ไว้เก็บหลักฐานเสมอ

## ค่าที่ใช้ใน workflow

`${{ ... }}` คือช่องที่ GitHub แทนค่าให้ก่อนรัน

| เขียน | ได้อะไร | ใช้กับ |
|---|---|---|
| `${{ github.sha }}` | commit SHA | tag ของ image |
| `${{ github.ref }}` | ชื่อ branch แบบเต็ม เช่น `refs/heads/main` | เงื่อนไข `if` |
| `${{ vars.NAME }}` | ค่าทั่วไปที่ตั้งในหน้า Settings | ที่อยู่ server |
| `${{ secrets.NAME }}` | ค่าลับ ถูกปิดเป็น `***` ใน log | รหัสผ่าน, key |

secret **ไม่ถูกส่งให้ PR จาก fork** ตามค่าเริ่มต้น เพราะใครก็เปิด PR ได้

### ส่งค่าข้าม step และข้าม job

```yaml
jobs:
  prepare:
    runs-on: ubuntu-latest
    outputs:
      version: ${{ steps.ver.outputs.version }}
    steps:
      - id: ver
        run: echo "version=1.0.${GITHUB_RUN_NUMBER}" >> "$GITHUB_OUTPUT"
  use:
    needs: prepare
    runs-on: ubuntu-latest
    env:
      VERSION: ${{ needs.prepare.outputs.version }}
    steps:
      - run: echo "ใช้เวอร์ชัน $VERSION"
```

เขียนค่าลงไฟล์ `$GITHUB_OUTPUT` → ประกาศใน `outputs` ของ job → อีก job อ่านผ่าน `needs` ([GitHub](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/pass-job-outputs))

## Cache กับ artifact

| | Cache | Artifact |
|---|---|---|
| ใช้กับ | ของที่โหลดซ้ำได้ เช่น library | ผลลัพธ์ที่ต้องเก็บ เช่น รายงาน |
| ถ้าหาย | ช้าลง แต่ยังทำงานได้ | เสียผลลัพธ์ |
| ข้อห้าม | ห้ามเก็บความลับ | ห้ามเก็บความลับ |

ที่มา: [GitHub: dependency caching](https://docs.github.com/en/actions/concepts/workflows-and-actions/dependency-caching)

## ทดสอบหลายเวอร์ชันพร้อมกัน

```yaml
strategy:
  matrix:
    python: ["3.12", "3.13"]
```

แล้วใช้ `${{ matrix.python }}` ใน `setup-python` GitHub จะแตกเป็นหนึ่ง job ต่อหนึ่งค่า ใช้เมื่อเราทำ library ที่คนอื่นใช้หลายเวอร์ชัน แอปที่รันใน image ของตัวเองไม่จำเป็น

## บังคับให้ผ่านก่อน merge

pipeline ที่แดงแต่ merge ได้แทบไม่มีประโยชน์ ใน repo ของตัวเอง ไปที่ **Settings → Rules → Rulesets** สร้างกฎสำหรับ `main`

- ต้องผ่าน pull request
- ต้องผ่าน status check ชื่อ `test` และ `image`

> ถ้าใช้ `paths` กับ check ที่บังคับ PR ที่ไม่แตะไฟล์เหล่านั้นอาจค้างรอ check ที่ไม่มีวันเริ่ม ใน repo ที่มีแอปเดียวให้เอา `paths` ออก

## Lab

1. สร้าง repo ใหม่ของตัวเอง คัดลอก `labs/demo` ไปไว้ที่ root ของ repo
2. เขียน workflow จาก **ไฟล์เปล่า** โดยดูเฉพาะตารางในหน้านี้ ให้มี lint กับ test
3. เปิด PR ที่ test พัง หาบรรทัดที่บอกสาเหตุใน log ให้เจอภายใน 1 นาที
4. ตั้ง ruleset แล้วยืนยันว่า PR นั้น merge ไม่ได้
5. **ทำให้พัง:** ลบ `actions/checkout` ออก อ่าน error แล้วอธิบาย

## เช็กความเข้าใจ

1. job `test` สร้างไฟล์ `report.txt` ทำไม job `image` หาไม่เจอ
2. `uses` กับ `run` ต่างกันอย่างไร
3. ทำไมต้องกำหนด `permissions`

<details><summary>เฉลย</summary>

1. คนละเครื่องกัน ต้องส่งผ่าน artifact
2. `uses` เรียก action สำเร็จรูป ส่วน `run` รันคำสั่ง shell ที่เราเขียน
3. ถ้ามีโค้ดอันตรายหลุดเข้ามาใน pipeline จะทำอะไรได้ไม่เกินสิทธิ์ที่ให้ไว้
</details>

[← 5.1](1-concepts.md) · [ถัดไป: 5.3 สร้างและเผยแพร่ image →](3-build-publish.md)
