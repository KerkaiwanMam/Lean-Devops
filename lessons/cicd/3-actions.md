# 5.3 เครื่องมือใน GitHub Actions ที่ใช้ทุกวัน

**จบตอนนี้ทำได้:** ส่งค่าและไฟล์ข้าม step และข้าม job เขียนเงื่อนไขที่ทำงานตรงกับที่ตั้งใจ ใช้ matrix, cache, artifact, concurrency และแยก workflow ไปใช้ซ้ำได้

**เวลา:** ประมาณ 3 ชั่วโมง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [5.2](2-first-workflow.md)

ผลลัพธ์ทุกชิ้นในตอนนี้มาจาก [`actions-lab.yml`](../../.github/workflows/actions-lab.yml) เปิดไฟล์กับ [หน้า run](https://github.com/KerkaiwanMam/Lean-Devops/actions/workflows/actions-lab.yml) คู่กันไปได้

## 1. ใครแทนค่า เมื่อไร

ต้นเหตุของความงงเกือบทั้งหมดในเรื่องนี้คือ มีของสองอย่างที่หน้าตาคล้ายกัน

| | `${{ github.sha }}` | `$GITHUB_SHA` |
|---|---|---|
| ใครแทนค่า | GitHub | shell บน runner |
| เมื่อไร | **ก่อน** ส่ง script ให้เครื่อง | ตอนรัน |
| ใช้ได้ที่ไหน | เกือบทุกที่ในไฟล์ YAML | เฉพาะใน `run` |
| อันตรายเมื่อ | ค่ามาจากคนนอก (ตอน 5.7) | ไม่มี ถ้าใส่ `"..."` ครอบ |

กฎที่ใช้ได้เสมอ: **ใน `run` ให้ใช้ตัวแปร shell ที่อื่นใช้ `${{ }}`** ถ้าค่าที่ต้องการไม่มีเป็นตัวแปร ให้ส่งผ่าน `env`

```yaml
- env:
    BRANCH: ${{ github.head_ref }}
  run: echo "มาจาก $BRANCH"
```

กลุ่มค่าที่เรียกใน `${{ }}` ได้เรียกว่า **context**

| Context | มีอะไร |
|---|---|
| `github` | `sha`, `ref`, `actor`, `event_name`, รายละเอียดของ event |
| `env` | ตัวแปรที่ตั้งในไฟล์ |
| `vars` | ค่าทั่วไปที่ตั้งใน Settings |
| `secrets` | ค่าลับ ถูกปิดเป็น `***` ใน log |
| `steps` | ผลของ step ก่อนหน้าที่มี `id` |
| `needs` | ผลของ job ที่รอ |
| `matrix` | ค่าของรอบนี้ใน matrix |

## 2. ส่งค่า

แต่ละ `run` คือ shell ใหม่ ตัวแปรจึงไม่ติดไปขั้นถัดไป GitHub แก้ด้วยการให้เราเขียนลงไฟล์ที่มันเตรียมไว้

```yaml
      - name: Set a variable for later steps
        run: |
          echo "COLOR=green" >> "$GITHUB_ENV"
          echo "same step: COLOR=[${COLOR:-}]"
      - run: echo "next step  COLOR=[$COLOR]"
```

```console
same step: COLOR=[]
next step  COLOR=[green]
```

ใน step เดียวกันยังว่างอยู่ เพราะ GitHub อ่านไฟล์ **หลัง** step จบ

ส่งข้าม job ต้องผ่านสามด่าน: เขียนลง `$GITHUB_OUTPUT` → ประกาศใน `outputs` ของ job → อีก job อ่านผ่าน `needs`

```yaml
  produce:
    runs-on: ubuntu-latest
    outputs:
      version: ${{ steps.ver.outputs.version }}
    steps:
      - id: ver
        run: echo "version=1.0.${GITHUB_RUN_NUMBER}" >> "$GITHUB_OUTPUT"

  consume:
    needs: produce
    runs-on: ubuntu-latest
    env:
      VERSION: ${{ needs.produce.outputs.version }}
    steps:
      - run: echo "version=$VERSION COLOR=[${COLOR:-}]"
```

```console
version=1.0.1 COLOR=[]
```

`VERSION` มาถึง แต่ `COLOR` หายไป เพราะ `GITHUB_ENV` อยู่แค่ใน job เดียว

| ต้องการ | ใช้ |
|---|---|
| ให้ step ถัดไปใน job เดียวกัน | `$GITHUB_ENV` |
| ให้ job อื่น หรือใช้ใน `if` | `$GITHUB_OUTPUT` |
| แสดงผลสวย ๆ ในหน้า run | `$GITHUB_STEP_SUMMARY` (เขียน Markdown) |
| เพิ่มโฟลเดอร์ใน `PATH` | `$GITHUB_PATH` |

**ถ้าสะกดชื่อ output ผิด จะได้ค่าว่าง ไม่ใช่ error** เป็นเหตุผลที่ควรตรวจค่าก่อนใช้กับงานสำคัญ เช่น `: "${VERSION:?ไม่มีเวอร์ชัน}"`

## 3. ส่งไฟล์: artifact

job อื่นหาไฟล์ของเราไม่เจอ ลองแล้วเป็นแบบนี้

```console
$ cat report.txt
cat: report.txt: No such file or directory
##[error]Process completed with exit code 1.
```

ต้องฝากไว้กับ GitHub แล้วให้อีก job มาโหลด

```yaml
      # job แรก
      - uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2
        with:
          name: report
          path: report.txt
          retention-days: 1
          if-no-files-found: error

      # job ที่สอง
      - uses: actions/download-artifact@9000827ccba6bdab643e8b6fd33ac0654aef8333 # v8.0.2
        with:
          name: report
      - run: cat report.txt
```

```console
Artifact report has been successfully uploaded! Final size is 146 bytes.
...
SHA256 digest of downloaded artifact is 7ba629711a926b2f24e453d07330ce72...
42 passed
```

- `if-no-files-found: error` สำคัญ ค่าเริ่มต้นแค่เตือน pipeline จะเขียวทั้งที่ไม่มีไฟล์
- เก็บไว้ 90 วันถ้าไม่ตั้ง รายงานชั่วคราวให้ตั้งสั้น ๆ
- repo สาธารณะ **ใครที่ login ก็โหลดได้** ห้ามใส่ความลับ

## 4. เงื่อนไข

```yaml
      - if: github.ref == 'refs/heads/main'
        run: ./deploy.sh
```

ใน `if` ไม่ต้องใส่ `${{ }}` และข้อความใช้ single quote เท่านั้น

### กับดักที่อันตรายที่สุดในไฟล์ workflow

```yaml
    if: ${{ github.ref == 'refs/heads/main' }} && ${{ github.event_name == 'push' }}
```

ดูเหมือนถูก แต่ **จริงเสมอ** เพราะ GitHub แทนค่าสองก้อนนั้นแล้วได้ข้อความ `false && true` ทั้งเส้น และข้อความที่ไม่ว่างถือว่าเป็นจริง เราลองบน branch ที่ไม่ใช่ `main`

```console
กำลัง deploy production จาก refs/heads/claude/serene-carson-so3wpp
```

branch ทดลองขึ้น production ไปแล้ว และไม่มี error ใด ๆ วิธีเขียนที่ถูกคือไม่ใส่เครื่องหมายเลย หรือครอบทั้งประโยคด้วยคู่เดียว

```yaml
    if: github.ref == 'refs/heads/main' && github.event_name == 'push'
```

`actionlint` จับข้อนี้ได้ก่อน push

```console
5/broken.yml:8:9: if: condition "..." is always evaluated to true because extra characters are around ${{ }} [if-cond]
```

### เมื่อขั้นก่อนหน้าพัง

ปกติ step ที่เหลือจะถูกข้าม เพราะ `if` ทุกตัวมี `success()` แฝงอยู่ เขียนฟังก์ชันสถานะลงไปเมื่อต้องการเปลี่ยน

| เขียน | ทำเมื่อ | ใช้กับ |
|---|---|---|
| ไม่เขียน | ทุกอย่างก่อนหน้าผ่าน | งานปกติ |
| `failure()` | มีอะไรพัง | เก็บ log, แจ้งเตือน |
| `!cancelled()` | ผ่านหรือพังก็ทำ เว้นแต่ถูกยกเลิก | อัปโหลดรายงาน test |
| `always()` | ทำแม้ถูกกดยกเลิก | ปล่อยทรัพยากรที่เสียเงิน |

`always()` ทำให้กดยกเลิกแล้วยังรันต่อ GitHub จึงแนะนำ `!cancelled()` สำหรับงานทั่วไป และเพราะ `!` มีความหมายพิเศษใน YAML ต้องเขียน `if: ${{ !cancelled() }}`

### `continue-on-error`

ให้ job ไปต่อแม้ step นี้พัง ผลที่เห็นมีสองค่า

```console
outcome=failure conclusion=success
```

`outcome` คือผลจริง `conclusion` คือผลหลังยกเว้นให้แล้ว ถ้าจะตรวจต่อให้ใช้ `steps.<id>.outcome == 'failure'` ใช้กับการทดลองเท่านั้น ถ้าใส่ให้ test ที่พังประจำ เท่ากับปิดสัญญาณเตือน

## 5. Shell: pipe ซ่อนความผิดพลาด

```yaml
      - run: pytest -q | tee report.txt
```

อยากเก็บผลลงไฟล์พร้อมแสดงบนจอ ดูไม่มีพิษภัย ผลจริงเมื่อมี test พัง

```console
FAILED test_total.py::test_total - assert (1 + 1) == 3
1 failed in 0.01s
```

แล้ว **step ขึ้นสีเขียว** เพราะ exit code ของ pipe คือของคำสั่งสุดท้าย และ `tee` ทำงานสำเร็จ แก้ด้วยการเขียน `shell: bash` ให้ชัด

```yaml
      - run: pytest -q | tee report.txt
        shell: bash
```

```console
1 failed in 0.01s
##[error]Process completed with exit code 1.
```

แปลกแต่จริง: ไม่เขียน GitHub ใช้ `bash -e` เขียนแล้วใช้ `bash --noprofile --norc -eo pipefail` ตัว `pipefail` คือสิ่งที่ต้องการ ตั้งครั้งเดียวทั้งไฟล์ได้

```yaml
defaults:
  run:
    shell: bash
```

อีกสองเรื่องของ shell

```console
$ cd /tmp && pwd        # step หนึ่ง
/tmp
$ pwd                   # step ถัดไป
/home/runner/work/Lean-Devops/Lean-Devops
```

`cd` ไม่ติดไปข้าม step ใช้ `working-directory` แทน และ

```console
line 2: ./check.sh: Permission denied
##[error]Process completed with exit code 126.
```

ไฟล์ไม่มีสิทธิ์รัน คนใช้ Windows เจอบ่อยเพราะเครื่องไม่เก็บสิทธิ์นี้ แก้ที่ Git: `git update-index --chmod=+x check.sh`

## 6. Matrix

ทดสอบหลายเวอร์ชันโดยเขียนครั้งเดียว

```yaml
  versions:
    strategy:
      fail-fast: false
      matrix:
        python: ["3.12", "3.13", "3.14"]
    runs-on: ubuntu-latest
    steps:
      - uses: actions/setup-python@6d4fd22b20465ccc0f7354476588e8df7c9ca0e0 # v7.1.0
        with:
          python-version: ${{ matrix.python }}
```

ได้สาม job ทำพร้อมกัน

- `fail-fast` ค่าเริ่มต้นคือ `true` ตัวหนึ่งพังแล้วตัวอื่นถูกยกเลิก ตั้ง `false` เมื่ออยากรู้ว่าพังเฉพาะเวอร์ชันไหน
- สองแกนคูณกัน `3 เวอร์ชัน × 2 ระบบ` = 6 job ระวังค่าใช้จ่าย
- `include` เพิ่มรายการพิเศษ `exclude` ตัดคู่ที่ไม่ต้องการ

ใช้เมื่อทำ library ที่คนอื่นเอาไปใช้หลายเวอร์ชัน **แอปที่รันใน image ของตัวเองไม่ต้องใช้** เพราะเวอร์ชันมีตัวเดียว

## 7. Cache

runner เป็นเครื่องใหม่ทุกครั้ง ของที่โหลดไว้จึงหายหมด cache คือการฝากโฟลเดอร์ไว้ใต้ชื่อหนึ่งชื่อ (**key**) แล้วขอคืนรอบหน้า

```yaml
      - uses: actions/setup-python@6d4fd22b20465ccc0f7354476588e8df7c9ca0e0 # v7.1.0
        with:
          python-version: "3.13"
          cache: pip
          cache-dependency-path: requirements*.txt
```

```console
Cache hit for: setup-python-Linux-x64-26.04-Ubuntu-python-3.13.18-pip-56ff216b5e7b...
Cache Size: ~15 MB (15436587 B)
```

ดู key ให้ดี มันประกอบด้วยระบบปฏิบัติการ เวอร์ชัน Python และ **hash ของไฟล์ requirements** แก้ไฟล์นั้นเมื่อไร key เปลี่ยน ก็จะโหลดใหม่เอง นี่คือหลักของ cache ที่ถูกต้อง: key ต้องเปลี่ยนเมื่อเนื้อหาควรเปลี่ยน

เครื่องมืออื่นใช้ `actions/cache` ตรง ๆ

```yaml
      - uses: actions/cache@55cc8345863c7cc4c66a329aec7e433d2d1c52a9 # v6.1.0
        with:
          path: ~/.npm
          key: npm-${{ runner.os }}-${{ hashFiles('**/package-lock.json') }}
          restore-keys: npm-${{ runner.os }}-
```

`restore-keys` คือทางสำรอง ถ้าไม่มีตัวที่ตรงเป๊ะ ให้เอาตัวล่าสุดที่ขึ้นต้นแบบนี้มาก่อน แล้วโหลดเฉพาะส่วนต่าง

ข้อจำกัด

- key หนึ่งเขียนได้ครั้งเดียว แก้ทับไม่ได้
- หาใน branch ตัวเองก่อน แล้วค่อยหาใน default branch **branch พี่น้องมองไม่เห็นกัน**
- มีเพดานรวมต่อ repo ค่าเริ่มต้น 10 GB เกินแล้วตัวที่ไม่ได้ใช้นานสุดถูกลบ
- ห้ามใส่ความลับ คนที่เปิด PR ได้ก็อ่าน cache ได้

| | Cache | Artifact |
|---|---|---|
| ใช้กับ | ของที่โหลดซ้ำได้ | ผลลัพธ์ที่ต้องเก็บ |
| ถ้าหาย | ช้าลง แต่ต้องยังทำงานได้ | เสียผลลัพธ์ |
| ข้าม run | ได้ | ปกติใช้ใน run เดียวกัน |

**วัดก่อนใช้** `pip install` ของเราใช้ 4 วินาที cache ช่วยได้ไม่มาก ส่วน image ที่ compile นาน ๆ ต่างกันหลายเท่า ตัวเลขจริงอยู่ในตอน 5.5

## 8. Concurrency

```yaml
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true
```

run ที่มี `group` เหมือนกันจะไม่ทำพร้อมกัน

| งาน | `cancel-in-progress` | เพราะ |
|---|---|---|
| ทดสอบ | `true` | ผลของ commit เก่าไม่มีใครสนใจแล้ว |
| deploy | `false` | ถูกตัดกลางคันแล้วระบบค้างครึ่งทาง |

ค่า `false` มีเรื่องที่คนไม่รู้: คิวรอได้ **แค่ตัวเดียว** มาเพิ่มอีกตัวที่รออยู่เดิมจะถูกยกเลิก ปกติไม่เป็นปัญหาเพราะตัวล่าสุดรวมของเก่าไว้แล้ว ถ้าทุกตัวต้องได้ทำ ให้ใส่ `queue: max`

## 9. ใช้ซ้ำ

พอมีหลาย repo หรือหลายแอป จะเริ่ม copy ไฟล์กัน มีสองวิธีแก้

**Reusable workflow** แยกทั้ง job ไปเป็นไฟล์ที่เรียกได้ ดูของจริงที่ [`python-check.yml`](../../.github/workflows/python-check.yml)

```yaml
# ผู้ถูกเรียก
on:
  workflow_call:
    inputs:
      directory:
        type: string
        required: true
      python-version:
        type: string
        default: "3.13"
```

```yaml
# ผู้เรียก: ใช้ uses ที่ระดับ job ไม่ใช่ step
  versions:
    strategy:
      matrix:
        python: ["3.12", "3.13", "3.14"]
    uses: ./.github/workflows/python-check.yml
    with:
      directory: labs/demo
      python-version: ${{ matrix.python }}
```

ในหน้าเว็บจะเห็นชื่อ `8. matrix (3.14) / check` คือ job ผู้เรียก / job ข้างใน

- `env` ของผู้เรียกไม่ส่งไปให้ ต้องผ่าน `inputs`
- secret ก็ไม่ส่ง ต้องระบุใน `secrets:` ทีละตัว
- สิทธิ์ของผู้ถูกเรียกลดได้ แต่เพิ่มเกินผู้เรียกไม่ได้

**Composite action** รวมหลาย step เป็น step เดียว สร้าง `.github/actions/setup/action.yml`

```yaml
name: setup
description: เตรียม Python และ dependency
runs:
  using: composite
  steps:
    - uses: actions/setup-python@6d4fd22b20465ccc0f7354476588e8df7c9ca0e0 # v7.1.0
      with:
        python-version: "3.13"
    - run: pip install -r requirements-dev.txt
      shell: bash # บังคับใส่ใน composite
```

เรียกด้วย `uses: ./.github/actions/setup` **หลัง checkout** เพราะอ่านไฟล์จาก workspace เอกสารปัจจุบันแนะนำรูปแบบใหม่ `uses: $/.github/actions/setup` ซึ่งใช้ไฟล์ของ commit ที่ workflow รันอยู่เสมอ ไม่ว่า workspace จะถูกแก้ไปอย่างไร

เลือกอย่างไร: ซ้ำทั้ง job ใช้ reusable workflow ซ้ำแค่ขั้นเตรียมเครื่องใช้ composite ซ้ำแค่สองที่ **ปล่อยให้ซ้ำไปก่อน** ไฟล์ที่อ่านจบในหน้าเดียวมีค่ากว่า

composite action ข้างบนเขียนตามเอกสาร ยังไม่ได้รันจริง ส่วนที่เหลือของตอนนี้ รวม reusable workflow รันแล้วทั้งหมด ยกเว้น `restore-keys` และ `queue: max`

## แบบฝึก

1. เขียนสอง job: ตัวแรกคำนวณเวอร์ชันจากวันที่ ตัวที่สองพิมพ์ออกมา แล้วลองสะกดชื่อ output ผิด ดูว่าเตือนไหม
2. เพิ่มตารางผล test ใน `$GITHUB_STEP_SUMMARY` แล้วไปดูที่หน้า run
3. ดู log ของ cache สองรอบติดกัน รอบแรกกับรอบสองต่างกันบรรทัดไหน แก้ `requirements.txt` แล้วดู key อีกครั้ง
4. **ทำให้พัง:** ทำ `pytest | tee` ให้เขียวทั้งที่ test พัง แล้วแก้
5. **ทำให้พัง:** ตั้ง `cancel-in-progress: true` ให้ workflow ที่มี `sleep 60` แล้ว push สองครั้ง ดูสถานะของรอบแรก
6. **โจทย์ซ่อม:** ทีมอยากให้ขั้น "ส่งแจ้งเตือนเมื่อพัง" ทำงาน เขียน `if: steps.test.outcome == 'failure'` แต่ไม่เคยทำงานเลย เพราะอะไร

<details><summary>แนวตอบข้อ 6</summary>

ไม่มีฟังก์ชันสถานะใน `if` จึงมี `success()` แฝงอยู่ พอ step ก่อนหน้าพัง เงื่อนไขทั้งก้อนเป็นเท็จ เขียน `if: failure() && steps.test.outcome == 'failure'` และ step นั้นต้องมี `id: test`
</details>

## เช็กความเข้าใจ

1. ตั้งตัวแปรใน `$GITHUB_ENV` แล้วใช้ในบรรทัดถัดไปของ step เดียวกัน ได้ค่าอะไร
2. ทำไม `if: ${{ A }} && ${{ B }}` เป็นจริงเสมอ
3. `pytest | tee out.txt` พังแล้วทำไม step เขียว
4. build ช้าลงเมื่อไม่มี cache แต่ไม่มีแล้ว build พัง ข้อไหนคือปัญหา
5. ทำไม deploy ไม่ควรใช้ `cancel-in-progress: true`

<details><summary>เฉลย</summary>

1. ค่าว่าง มีผลตั้งแต่ step ถัดไป
2. แทนค่าแล้วกลายเป็นข้อความยาวหนึ่งเส้นที่ไม่ว่าง ซึ่งถือว่าเป็นจริง
3. exit code ของ pipe มาจาก `tee` ต้องมี `pipefail` โดยเขียน `shell: bash`
4. ข้อหลัง cache หายได้ทุกเมื่อ pipeline ต้องทำงานได้โดยไม่มีมัน
5. อาจถูกตัดกลางคันจนระบบอยู่ในสภาพครึ่ง ๆ กลาง ๆ
</details>

## อ่านต่อ

- [Contexts reference](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts) และ [Expressions](https://docs.github.com/en/actions/reference/workflows-and-actions/expressions)
- [Dependency caching](https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching)
- [Reuse workflows](https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows)

[← 5.2](2-first-workflow.md) · [ถัดไป: 5.4 Test ใน CI →](4-testing.md)
