# 5.2 Workflow แรกบน GitHub Actions

**จบตอนนี้ทำได้:** เขียน workflow จากไฟล์เปล่าให้ทดสอบโค้ดเองทุก push อ่าน log จริงออกทุกช่วง และรู้ว่าเครื่องที่รันให้มีอะไรบ้าง

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [5.1](1-concepts.md), มีบัญชี GitHub

## 1. เริ่มจากไฟล์ที่เล็กที่สุด

GitHub Actions คือบริการที่คอยดูว่า repo มีเหตุการณ์อะไรเกิดขึ้น แล้วยืมเครื่องคอมพิวเตอร์ให้เราหนึ่งเครื่องเพื่อรันคำสั่งที่เขียนไว้ เสร็จแล้วก็ทิ้งเครื่องนั้นไป เราสั่งด้วยไฟล์ YAML ใน `.github/workflows/`

สร้าง repo ทดลองของตัวเอง แล้วสร้าง `.github/workflows/hello.yml`

```yaml
on: push

jobs:
  hello:
    runs-on: ubuntu-latest
    steps:
      - run: echo "สวัสดีจาก $(hostname)"
```

push แล้วเปิดแท็บ **Actions** จะเห็นงานหนึ่งงานที่เป็นสีเขียว นี่คือ workflow ที่สมบูรณ์แล้ว ทุกอย่างที่เหลือในบทนี้คือการเติมจากห้าบรรทัดนี้

ถ้าแท็บ Actions ว่างเปล่า มักเป็นหนึ่งในสามอย่าง: ไฟล์อยู่ผิดโฟลเดอร์ (ต้องเป็น `.github/workflows` มี s), นามสกุลไม่ใช่ `.yml` หรือ `.yaml`, หรือ YAML ย่อหน้าผิด

## 2. ห้าคำที่ต้องรู้

```mermaid
flowchart TB
  E[Event: push] --> W[Workflow: demo-ci.yml]
  W --> J1[Job: test<br/>เครื่องที่ 1]
  W --> J2[Job: image<br/>เครื่องที่ 2]
  J1 --> S1[Step: checkout] --> S2[Step: pip install] --> S3[Step: pytest]
  J1 -. needs .-> J2
```

- **Event** เหตุการณ์ที่ทำให้เริ่ม เช่น push หรือเปิด pull request (PR)
- **Workflow** ไฟล์ YAML หนึ่งไฟล์ รันหนึ่งครั้งเรียกว่า **run**
- **Job** กลุ่มงานบนเครื่องหนึ่งเครื่อง หลาย job **ทำพร้อมกัน** ถ้าไม่สั่งให้รอ
- **Step** งานย่อย ทำทีละขั้นจากบนลงล่าง ใช้ไฟล์ร่วมกันได้เพราะอยู่เครื่องเดียวกัน
- **Runner** เครื่องที่รัน job

**ข้อที่ต้องจำให้ขึ้นใจ: คนละ job คือคนละเครื่อง** ไฟล์ที่ job แรกสร้าง job ที่สองมองไม่เห็น ความผิดพลาดของมือใหม่จำนวนมากมาจากข้อนี้

## 3. เครื่องที่ได้มามีอะไรอยู่

repo นี้มี workflow ชื่อ [`actions-lab`](../../.github/workflows/actions-lab.yml) สำหรับทดลองโดยเฉพาะ job แรกถามเครื่องว่าเป็นใคร ผลจริงเมื่อ 1 มกราคม 2027

```console
$ pwd; ls -A | wc -l
/home/runner/work/Lean-Devops/Lean-Devops
0
$ echo "$PRETTY_NAME"
Ubuntu 26.04.1 LTS
cpu=4 memory=15GB user=runner
$ df -h / | tail -1
/dev/root       145G   59G   86G  41% /
$ docker --version; python3 --version; node --version
Docker version 29.4.2, build 055a478
Python 3.14.4
v24.24.0
```

สามเรื่องที่ได้จากตรงนี้

1. **โฟลเดอร์ทำงานว่างเปล่า** เลข `0` คือจำนวนไฟล์ GitHub ไม่ได้เอาโค้ดมาวางให้ ต้องสั่งเองด้วย `actions/checkout`
2. **`ubuntu-latest` เปลี่ยนได้** วันนี้ชี้ไปที่ 26.04 ปีหน้าจะเป็นตัวอื่น ถ้าต้องการความแน่นอนให้เขียน `ubuntu-26.04`
3. **Python ในเครื่องคือ 3.14 แต่ image ของเราใช้ 3.13** ถ้าใช้ของที่ติดมากับเครื่อง จะทดสอบด้วยเวอร์ชันหนึ่งแล้วขึ้นจริงด้วยอีกเวอร์ชันหนึ่ง จึงต้องระบุเองด้วย `actions/setup-python`

runner มาตรฐานใช้ฟรีกับ repo สาธารณะ ส่วน repo ส่วนตัวมีโควตาตามแผนแล้วคิดเงินตามนาที ([ราคา](https://docs.github.com/en/billing/reference/actions-runner-pricing))

## 4. Workflow ที่ทดสอบแอปจริง

ขยายไฟล์แรกให้ทดสอบ `demo` สมมติว่าคัดลอก `labs/demo` มาไว้ที่ root ของ repo ตัวเอง

```yaml
name: ci

on:
  push:
  pull_request:

permissions:
  contents: read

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
      - run: pip install -r requirements-dev.txt
      - run: ruff check .
      - run: pytest -q
```

| ส่วน | ทำอะไร | ถ้าไม่มี |
|---|---|---|
| `name` | ชื่อในหน้าเว็บ | ใช้ชื่อไฟล์แทน |
| `permissions` | จำกัดสิทธิ์ของบัตรผ่านที่ job ได้รับ | ได้ตามค่าของ repo ซึ่งอาจกว้างเกินไป |
| `timeout-minutes` | ตัดเมื่อเกินเวลา | งานที่ค้างจะอยู่ได้ถึง 6 ชั่วโมง |
| `uses` | เรียก **action** ซึ่งคือโปรแกรมสำเร็จรูปที่คนอื่นเขียนไว้ | |
| `with` | ค่าที่ส่งให้ action | |
| `run` | รันคำสั่ง shell ของเรา | |
| `persist-credentials: false` | ไม่ทิ้งบัตรผ่านไว้ในเครื่องหลังดึงโค้ด | step หลังจากนั้นหยิบไปใช้ได้ |
| `@3d3c42e...` | ระบุเวอร์ชันของ action ด้วย commit SHA | tag ถูกย้ายไปชี้โค้ดอื่นได้ ([ตอน 5.7](7-security.md)) |

> **ใส่เครื่องหมายคำพูดรอบเลขเวอร์ชันเสมอ** YAML อ่าน `3.10` เป็นตัวเลข แล้วตัดศูนย์ท้ายเหลือ `3.1` ผลจริงคือ `The version '3.1' with architecture 'x64' was not found` ซึ่งทำให้งงมากเพราะในไฟล์เขียนว่า 3.10

## 5. อ่าน log จริง

ตัวอย่างนี้มาจาก job `test` ของ [`demo-ci`](https://github.com/KerkaiwanMam/Lean-Devops/actions/workflows/demo-ci.yml) ตัดมาเฉพาะช่วงสำคัญ log เต็มมี 275 บรรทัด แต่อ่านแค่สี่ช่วงก็พอ

**ช่วงที่ 1: เครื่องและสิทธิ์**

```console
Current runner version: '2.338.2'
Runner Image
  Image: ubuntu-26.04
  Version: 20261220.41.1
GITHUB_TOKEN Permissions
  Contents: read
  Metadata: read
```

อยู่ใน step ชื่อ **Set up job** เวลาเครื่องเราผ่านแต่ CI ไม่ผ่าน ให้มาดูเวอร์ชันตรงนี้ก่อน `Metadata: read` ได้มาเสมอแม้ไม่ขอ

**ช่วงที่ 2: ดึงโค้ด**

```console
git fetch --no-tags --prune --no-recurse-submodules --depth=1 origin +b4a2b2a7...
b4a2b2a732209647dc84d9f3b41339fb47885610
```

`--depth=1` แปลว่าได้มาแค่ commit เดียว ไม่มีประวัติ และไม่มี tag ถ้า pipeline ต้องใช้ `git log` หรือ `git describe` ต้องใส่ `fetch-depth: 0` ใต้ `with`

**ช่วงที่ 3: คำสั่งของเรา**

```console
Run pytest -q
  pytest -q
  shell: /usr/bin/bash -e {0}
.........                                                                [100%]
9 passed in 0.90s
```

`bash -e` แปลว่าหยุดทันทีเมื่อมีคำสั่งใดล้มเหลว (มีข้อยกเว้นสำคัญเรื่อง pipe ในตอน 5.3)

**ช่วงที่ 4: เก็บกวาด** บรรทัดที่ขึ้นต้นว่า `Post job cleanup` คือ action แต่ละตัวทำงานปิดท้าย ไม่ใช่ error

### เวลาที่ใช้

| Job | รวม | ส่วนที่นานที่สุด |
|---|---|---|
| `test` | 8 วินาที | `pip install` 4 วินาที, pytest 1 วินาที |
| `image` | 26 วินาที | เปิดแอปพร้อม Redis 13 วินาที, build 11 วินาที |
| ทั้ง run | 42 วินาที | |

8 + 26 = 34 แต่ทั้ง run ใช้ 42 ส่วนที่หายไปคือเวลารอเครื่องและเตรียมเครื่อง การแตก job เล็ก ๆ จำนวนมากจึงไม่ได้ทำให้เร็วขึ้นเสมอ

## 6. เมื่อมันแดง

ลบ step `checkout` ออก แล้วดูว่าเกิดอะไรขึ้น ผลจริงจากโจทย์ซ่อมข้อ 1 ในตอน 5.8

```console
Successfully set up CPython (3.13.18)
##[error]An error occurred trying to start process '/usr/bin/bash' with working directory
'/home/runner/work/Lean-Devops/Lean-Devops/labs/demo'. No such file or directory
```

อ่านเผิน ๆ เหมือน bash หาย แต่สิ่งที่ไม่มีคือ **โฟลเดอร์ `labs/demo`** เพราะเครื่องว่างเปล่า ข้อความ error มักพูดถึงอาการ ต้องแปลกลับไปหาสาเหตุ

วิธีอ่าน run ที่แดง

1. เปิด run → job ที่มีกากบาท → step ที่มีกากบาท มันกางให้เอง
2. หา error **ตัวแรก** ตัวหลัง ๆ มักเป็นผลตามมา
3. ดู step ก่อนหน้าว่าได้ค่าที่คิดไหม
4. รันคำสั่งเดียวกันในเครื่องเรา

## 7. Event ที่ใช้จริง

| Event | เริ่มเมื่อ | ใช้กับ |
|---|---|---|
| `push` | มี commit ใหม่ | ทดสอบ, เผยแพร่เมื่อเข้า `main` |
| `pull_request` | เปิดหรือแก้ PR | ทดสอบก่อนรวม |
| `workflow_dispatch` | กดปุ่ม **Run workflow** เอง | งานที่ทำเป็นครั้งคราว |
| `schedule` | ตามเวลา | สแกนช่องโหว่ตอนกลางคืน |
| `push` พร้อม `tags: ["v*"]` | push tag | ออกเวอร์ชัน |
| `workflow_call` | workflow อื่นเรียก | ใช้ซ้ำ (ตอน 5.3) |

กรองให้แคบลงได้ด้วย `branches` และ `paths` ไฟล์ [`demo-ci.yml`](../../.github/workflows/demo-ci.yml) ใช้แบบนี้ แก้แค่บทเรียนจึงไม่เสียเวลารัน

```yaml
on:
  pull_request:
    paths: ["labs/demo/**", ".github/workflows/demo-ci.yml"]
  push:
    paths: ["labs/demo/**", ".github/workflows/demo-ci.yml"]
```

เรื่องที่เอกสารบอกไว้แต่คนมักรู้ตอนเจอเอง

- **`pull_request` ไม่ได้ทดสอบ branch ของคุณ** มันทดสอบ commit ชั่วคราวที่รวม branch กับปลายทางแล้ว จึงพังได้ทั้งที่ branch เดี่ยว ๆ ผ่าน และถ้ามี merge conflict จะไม่เริ่มเลย
- **ใช้ทั้ง `push` และ `pull_request` โดยไม่กรอง** PR หนึ่งอันจะรันสองรอบ แก้โดยให้ `push` เริ่มเฉพาะ `branches: [main]`
- **`schedule` รันเฉพาะบน default branch และอาจช้าหรือถูกข้าม** โดยเฉพาะต้นชั่วโมงที่คนใช้เยอะ อย่าใช้กับงานที่ต้องตรงเวลา เวลาเป็น UTC เว้นแต่ใส่ `timezone: "Asia/Bangkok"` คู่กับ `cron` และใน repo สาธารณะที่ไม่มีความเคลื่อนไหว 60 วันจะถูกปิดเอง
- **ปุ่มของ `workflow_dispatch` จะโผล่เมื่อไฟล์อยู่บน default branch แล้ว** เขียนบน branch อื่นแล้วหาปุ่มไม่เจอเป็นเรื่องปกติ
- **push ที่ทำด้วย `GITHUB_TOKEN` ไม่ปลุก workflow อื่น** ตั้งใจออกแบบไว้กันวนไม่จบ

## 8. ไฟล์จริงของ repo นี้

`demo-ci.yml` มีสอง job ส่วนที่ยังไม่ได้อธิบายคือ

```yaml
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

defaults:
  run:
    working-directory: labs/demo
```

`concurrency` จับ run ที่อยู่กลุ่มเดียวกันไม่ให้ซ้อน push สามครั้งติดกันบน branch เดียว รอบเก่าจะถูกยกเลิก `defaults` ทำให้ทุก `run` เริ่มที่โฟลเดอร์นั้น **แต่ไม่มีผลกับ `uses`** จึงต้องเขียน path เต็มใน `cache-dependency-path`

```yaml
  image:
    needs: test
    steps:
      # ...
      - name: Show logs on failure
        if: failure()
        run: docker compose logs --tail 100
```

`needs: test` รอให้ `test` ผ่านก่อน ส่วน `if: failure()` ทำเฉพาะเมื่อ step ก่อนหน้าพัง **ใส่ไว้ทุกครั้งที่เปิด container ใน CI** เพราะพอ job จบเครื่องจะหายไปพร้อมหลักฐานทั้งหมด

## แบบฝึก

1. สร้าง repo ทดลอง เขียน workflow ของหัวข้อ 4 จาก **ไฟล์เปล่า** โดยดูแค่ตาราง ไม่ copy
2. เปิด log ของตัวเอง หาให้เจอ: เวอร์ชันของ Ubuntu, สิทธิ์ของ token, commit ที่ทดสอบ และเวลาของแต่ละ step
3. เปิด PR ที่ test พัง ให้เพื่อนจับเวลาว่าคุณหาบรรทัดสาเหตุเจอในกี่วินาที
4. **ทำให้พัง:** เขียน `python-version: 3.10` แบบไม่มีเครื่องหมายคำพูด
5. **ทำให้พัง:** ย่อหน้า `steps:` ผิดหนึ่งช่อง แล้วดูว่า GitHub บอกที่ไหน (ไม่ใช่ใน log เพราะยังไม่มี job)
6. **โจทย์ซ่อม:** workflow รัน `git describe --tags` แล้วได้ `fatal: No names found` ทั้งที่ repo มี tag แก้อย่างไร

<details><summary>แนวตอบข้อ 5 และ 6</summary>

ข้อ 5: run จะขึ้นว่าล้มเหลวพร้อมข้อความ Invalid workflow file และเลขบรรทัดในหน้า run ไม่มี job ให้เปิดดู ตรวจก่อน push ได้ด้วย [actionlint](https://github.com/rhysd/actionlint)

ข้อ 6: checkout ดึงมาแบบ `--depth=1 --no-tags` ใส่ `fetch-depth: 0` ใต้ `with` ของ checkout
</details>

## เช็กความเข้าใจ

1. job `test` สร้างไฟล์ `report.txt` ทำไม job `image` หาไม่เจอ
2. `uses` กับ `run` ต่างกันอย่างไร
3. ทำไมไม่ใช้ Python ที่ติดมากับ runner
4. branch ของเราผ่านทุก test แต่ PR แดง เป็นไปได้อย่างไร
5. ตั้ง `working-directory` ใน `defaults` แล้ว ทำไม action ยังหาไฟล์ไม่เจอ

<details><summary>เฉลย</summary>

1. คนละเครื่องกัน ต้องส่งผ่าน artifact (ตอน 5.3)
2. `uses` เรียกโปรแกรมสำเร็จรูป `run` รันคำสั่ง shell ที่เราเขียน
3. เวอร์ชันเปลี่ยนตาม image ของ runner และไม่ตรงกับที่ใช้จริง
4. PR ทดสอบผลรวมกับปลายทาง ซึ่งอาจมีโค้ดใหม่ที่เข้ากันไม่ได้
5. `defaults.run` มีผลเฉพาะ `run`
</details>

## อ่านต่อ

- [Understanding GitHub Actions](https://docs.github.com/en/actions/get-started/understand-github-actions)
- [Workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax) เปิดค้างไว้ตอนเขียน
- [Events that trigger workflows](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows)

[← 5.1](1-concepts.md) · [ถัดไป: 5.3 เครื่องมือใน Actions →](3-actions.md)
