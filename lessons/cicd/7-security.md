# 5.7 ความปลอดภัยของ pipeline

**จบตอนนี้ทำได้:** บอกได้ว่า workflow หนึ่งไฟล์ถือสิทธิ์อะไร ถ้าถูกเจาะจะเสียหายแค่ไหน และปิดช่องที่พบบ่อยได้ด้วยตัวเอง

**เวลา:** ประมาณ 2 ชั่วโมงครึ่ง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** [5.3](3-actions.md), [5.6](6-deploy.md)

## 1. ทำไม pipeline เป็นเป้า

คิดจากมุมคนร้าย เจาะเครื่องของนักพัฒนาหนึ่งคนได้ของของคนเดียว แต่เจาะ pipeline ได้ครบ: โค้ดทั้งหมด สิทธิ์เขียน registry กุญแจ server และ key ของ cloud แถมมันรันโค้ดของคนอื่นเป็นปกติอยู่แล้ว ทั้ง action และ dependency หลายร้อยตัว จึงไม่มีใครแปลกใจ

ถามสามข้อกับทุก job

1. **ถือสิทธิ์อะไร** token, secret, key
2. **รันโค้ดของใครบ้าง** action, dependency, โค้ดจาก PR
3. **ใครทำให้มันเริ่มได้** คนในทีม หรือใครก็ได้ในโลก

job ที่อันตรายคือ job ที่คำตอบทั้งสามข้อแย่พร้อมกัน งานของเราคือทำให้ไม่มี job แบบนั้น

## 2. สิทธิ์ของ GITHUB_TOKEN

ทุก job ได้บัตรผ่านชั่วคราวที่หมดอายุเมื่อ job จบ เริ่มจากให้อ่านอย่างเดียว

```yaml
permissions:
  contents: read
```

แล้วเพิ่มเฉพาะ job ที่ต้องใช้ ลองใช้ token นี้สร้าง label ใน repo ผลจริง

```console
$ gh api "repos/$GITHUB_REPOSITORY" --jq .full_name
KerkaiwanMam/Lean-Devops
$ gh api --method POST "repos/$GITHUB_REPOSITORY/labels" --field name=should-not-exist
gh: Resource not accessible by integration (HTTP 403)
```

อ่านได้ เขียนไม่ได้ **จำข้อความ `Resource not accessible by integration` ไว้** มันแปลว่าขาดสิทธิ์ใน `permissions` ไม่ใช่ token เสีย

| สิทธิ์ | ใช้เมื่อ |
|---|---|
| `contents: read` | checkout |
| `contents: write` | สร้าง release หรือ push กลับ ควรเลี่ยง |
| `packages: write` | push image |
| `pull-requests: write` | เขียน comment ใน PR |
| `id-token: write` | ขอ OIDC token ไป cloud ไม่ได้ให้สิทธิ์เขียนอะไรใน GitHub |

เมื่อเขียน `permissions` แล้ว ทุกอย่างที่ไม่ได้ระบุจะเป็น `none` และ `persist-credentials: false` ใน checkout ทำให้ token ไม่ค้างอยู่ใน config ของ Git ให้ขั้นถัดไปหยิบ

## 3. โค้ดของคนอื่น

`uses: actions/checkout@v7` ใช้ tag ซึ่งเจ้าของ หรือคนที่เจาะบัญชีเจ้าของได้ **ย้ายไปชี้โค้ดอื่นได้ทุกเมื่อ** ไฟล์ของเราไม่เปลี่ยนแม้แต่ตัวเดียวแต่โค้ดที่รันเปลี่ยนไปแล้ว เกิดขึ้นจริงกับ `trivy-action` เมื่อมีนาคม 2026 ซึ่งเป็นเครื่องมือด้านความปลอดภัยเสียเอง ([กรณีศึกษา](../11-devsecops.md#111-กรณีศึกษา-เครื่องมือความปลอดภัยถูกเจาะเสียเอง))

### วิธีที่ 1: ระบุด้วย commit SHA

```yaml
- uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
```

SHA คำนวณจากเนื้อหา จึงเปลี่ยนโค้ดโดยไม่เปลี่ยน SHA ไม่ได้ หาได้ด้วย

```bash
git ls-remote --tags https://github.com/actions/checkout 'v7.0.1*'
```

ถ้ามีบรรทัดที่ลงท้าย `^{}` ให้ใช้บรรทัดนั้น เพราะอีกบรรทัดคือ SHA ของป้าย ไม่ใช่ของ commit

จุดอ่อน: action ที่เราเรียกอาจเรียก action อื่นด้วย tag อีกที ซึ่ง SHA ของเราคุมไม่ถึง

### วิธีที่ 2: lockfile

GitHub มีไฟล์ล็อกสำหรับ workflow แล้ว แนวคิดเดียวกับ `package-lock.json`

```bash
gh extension install github/gh-actions-lock
gh actions-lock
```

ได้ `.github/workflows/actions.lock` ที่บันทึก commit ของทุก action รวมถึงตัวที่ถูกเรียกต่อ ๆ กัน พร้อมเลขประจำตัวของ repo ต้นทาง ใน workflow เขียนเป็น tag ที่อ่านง่ายได้ตามเดิม GitHub แนะนำวิธีนี้แทนการเขียน SHA เองสำหรับ repo ที่เริ่มใช้ ([เอกสาร](https://docs.github.com/en/actions/concepts/security/workflow-dependency-lockfiles)) ข้อยกเว้นคือ reusable workflow จาก repo อื่น ยังต้องระบุ SHA เอง

repo นี้ใช้วิธีที่ 1 เพราะอ่านแล้วเห็นครบในไฟล์เดียว เหมาะกับการเรียน

### ไม่ว่าวิธีไหน ต้องอัปเดต

ล็อกแล้วไม่เคยขยับคือการเก็บช่องโหว่เก่าไว้ ให้ Dependabot เปิด PR ให้ สร้าง `.github/dependabot.yml`

```yaml
version: 2
updates:
  - package-ecosystem: github-actions
    directory: /
    schedule:
      interval: weekly
    cooldown:
      default-days: 7
```

`cooldown` รอเจ็ดวันก่อนเสนอเวอร์ชันใหม่ (ไม่ตั้งจะรอ 3 วัน) เผื่อเวลาให้คนอื่นเจอปัญหาก่อน ส่วนการอัปเดตที่อุดช่องโหว่ไม่ถูกหน่วง

**และก่อนทั้งหมด: ลดจำนวน** `run: gh release create` หนึ่งบรรทัดแทน action ได้หลายตัว

## 4. Script injection

ช่องโหว่ที่พบบ่อยในไฟล์ที่เขียนเอง เราจำลองด้วยค่าที่คนนอกอาจใส่เป็นชื่อ PR

```yaml
      - name: Unsafe
        run: echo "title is ${{ matrix.title }}"
      - name: Safe
        env:
          TITLE: ${{ matrix.title }}
        run: echo "title is $TITLE"
```

ค่าที่ใส่คือ `a"; echo "HACKED by $(whoami)"; echo "` ผลจริง

```console
# Unsafe
Run echo "title is a"; echo "HACKED by $(whoami)"; echo ""
title is a
HACKED by runner

# Safe
title is a"; echo "HACKED by $(whoami)"; echo "
```

ดูบรรทัด `Run` ของแบบแรก GitHub แทนค่าลงในตัว script **ก่อน** ที่ shell จะอ่าน ข้อความจึงกลายเป็นคำสั่ง แบบที่สอง shell ได้รับเป็นค่าของตัวแปร ไม่ตีความ

ถ้า job นั้นมี secret คนที่เปิด PR ก็ได้ secret ไป โดยไม่ต้องมีสิทธิ์ใน repo เลย

**ค่าที่คนนอกกำหนดได้:** ชื่อและเนื้อหาของ PR กับ issue, comment, **ชื่อ branch** (`github.head_ref`), ข้อความ commit, ชื่อและอีเมลผู้เขียน

กฎที่จำง่าย: **ไม่มี `${{ }}` ใน `run` เลย** ส่งผ่าน `env` ทุกครั้ง แม้ค่าจะปลอดภัย เพราะคนอ่านต่อจะไม่ต้องคิดว่าตัวไหนปลอดภัย และต้องใส่ `"$TITLE"` ครอบด้วยเสมอ

## 5. Secret

| ระดับ | ใครใช้ได้ | ใช้กับ |
|---|---|---|
| Repository | ทุก workflow ใน repo | ค่าที่ไม่ร้ายแรง |
| **Environment** | job ที่ระบุ environment และผ่านกฎ | กุญแจ production |
| Organization | repo ที่เลือก | ค่ากลาง |

สิ่งที่คนมักไม่รู้: **ใครที่ push ได้ก็อ่าน repository secret ได้ทุกตัว** แค่เขียน workflow มาเรียก จึงควรเก็บของสำคัญไว้ใน environment ที่จำกัด branch

### การปิดใน log ช่วยได้แค่ไหน

GitHub แทนความลับด้วย `***` เราลองสามแบบกับค่าปลอม

```bash
value="not-a-real-secret-123"
echo "::add-mask::$value"
echo "plain:  $value"
echo "base64: $(printf %s "$value" | base64)"
echo "split:  ${value:0:10} ${value:10}"
```

```console
plain:  ***
base64: ***
split:  not-a-real -secret-123
```

แบบตรงตัวถูกปิด แบบ base64 ก็ถูกปิด ณ วันที่ทดสอบ แต่แค่แบ่งเป็นสองท่อนก็ **หลุดทั้งหมด** เอกสารก็บอกไว้ว่าไม่รับประกันค่าที่ถูกแปลง การปิดจึงกันอุบัติเหตุ ไม่ได้กันคนตั้งใจ

- อย่าเก็บ JSON ทั้งก้อนเป็น secret เดียว แยกเป็นค่าละตัว ไม่อย่างนั้นค่าย่อยข้างในไม่ถูกปิด
- ค่าลับที่สร้างระหว่างทางต้องสั่ง `::add-mask::` เอง ก่อนพิมพ์
- อย่าใช้ `set -x` ใน step ที่มีความลับ

> **หลุดแล้วต้องยกเลิกทันที** ลบ log ไม่พอ เพราะไม่รู้ว่าใครเห็นไปแล้ว ลำดับคือ ยกเลิกของเก่า → ออกใหม่ → ดูว่าถูกใช้ไปหรือยัง

## 6. PR จากคนนอก

repo สาธารณะ ใครก็ fork แล้วส่ง PR ที่แก้ `pytest` ให้ทำอะไรก็ได้ GitHub จึงให้ event `pull_request` จาก fork ได้ token ที่อ่านได้อย่างเดียว และ **ไม่มี secret** workflow ที่ต้องใช้ secret จะเห็นค่าว่างใน PR แบบนี้ เป็นเรื่องที่ตั้งใจ

แล้วก็มี `pull_request_target` ซึ่งมี secret ครบ เพราะออกแบบมาให้รัน **โค้ดของ repo เรา** ไม่ใช่ของ PR อันตรายเกิดเมื่อมีคนทำแบบนี้

```yaml
# ห้ามทำ
on: pull_request_target
jobs:
  test:
    steps:
      - uses: actions/checkout@...
        with:
          ref: ${{ github.event.pull_request.head.sha }}   # โค้ดของคนนอก
      - run: make test                                       # รันพร้อม secret ของเรา
```

เรียกว่า **pwn request** เป็นต้นเหตุของการเจาะหลายครั้ง ปัจจุบัน GitHub ปิด event นี้ไว้เป็นค่าเริ่มต้นใน repo สาธารณะ และ `actions/checkout` ปฏิเสธโค้ดจาก fork เว้นแต่จะเปิดเอง ถ้าเจอคำแนะนำให้ปิดการป้องกันสองอย่างนี้ ให้หยุดคิดก่อน เกือบทุกกรณีใช้ `pull_request` ธรรมดาได้

`workflow_run` กับ `issue_comment` มีสิทธิ์สูงแบบเดียวกัน ใช้หลักเดียวกัน

## 7. Self-hosted runner

เอาเครื่องตัวเองมาเป็น runner ได้ มีเหตุผลที่ดี เช่น ต้องเข้า network ภายใน แต่ต่างจากของ GitHub ตรงที่ **เครื่องไม่ถูกทิ้งหลัง job จบ**

- งานก่อนหน้าทิ้งอะไรไว้ให้งานถัดไปได้
- อยู่ใน network บริษัท ถูกเจาะแล้วเดินต่อไปที่อื่นได้
- **กับ repo สาธารณะแทบไม่ควรใช้เลย** เพราะ PR ของคนแปลกหน้าจะได้รันบนเครื่องเรา

ถ้าจำเป็น ใช้กับ repo ส่วนตัวเท่านั้น ตั้งเป็นแบบใช้ครั้งเดียวทิ้ง และจำกัดว่า repo ไหนใช้ได้

## 8. เลิกใช้ key ถาวรกับ cloud

key ของ AWS ที่เก็บใน secret มีอายุจนกว่าจะมีคนจำได้ว่าต้องเปลี่ยน **OIDC** แก้ตรงนี้: GitHub ออกบัตรที่ระบุว่า "นี่คือ job ของ repo X บน branch main" cloud ตรวจลายเซ็นแล้วให้สิทธิ์ชั่วคราวราวหนึ่งชั่วโมง ไม่มีอะไรให้ขโมยค้างไว้

```mermaid
sequenceDiagram
  participant J as Job
  participant G as GitHub OIDC
  participant A as AWS
  J->>G: ขอบัตร (ต้องมี id-token: write)
  G-->>J: JWT: repo, branch, environment
  J->>A: ส่ง JWT ขอใช้ role
  A->>A: ตรวจลายเซ็นและเงื่อนไข
  A-->>J: credential ชั่วคราว
```

จุดตายคือเงื่อนไขฝั่ง cloud **ต้องระบุ repo และ environment ให้แคบ** ถ้าเขียนกว้าง repo อื่นก็ขอใช้ role ได้ ทำจริงใน[บท AWS](../06-cloud.md)

## 9. ตรวจ workflow ของตัวเอง

- [ ] `permissions: contents: read` ที่ระดับบน เพิ่มเฉพาะ job
- [ ] action ทุกตัวระบุด้วย SHA หรืออยู่ใน lockfile และมี Dependabot
- [ ] ไม่มี `${{ }}` ใน `run`
- [ ] ไม่มี `pull_request_target` หรือมีแต่ไม่แตะโค้ดของ PR
- [ ] กุญแจ production อยู่ใน environment ที่จำกัด branch
- [ ] job ที่ถือกุญแจไม่ได้ติดตั้ง dependency
- [ ] กุญแจทำได้เท่าที่จำเป็น (forced command, role ที่แคบ)
- [ ] ทุก job มี `timeout-minutes`
- [ ] มีคน review การแก้ `.github/workflows/` เสมอ ใช้ไฟล์ `CODEOWNERS` บังคับได้

เครื่องมือช่วย: [actionlint](https://github.com/rhysd/actionlint) จับ injection และไวยากรณ์ [zizmor](https://docs.zizmor.sh/) เน้นความปลอดภัย ทั้งสองรันในเครื่องได้

## 10. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

หัวข้อ 2, 4 และ 5 เป็นผลจาก [`actions-lab`](../../.github/workflows/actions-lab.yml) ที่รันจริง หัวข้อ 3 วิธีที่ 2, `cooldown` และหัวข้อ 6–8 เขียนตามเอกสาร

## แบบฝึก

1. ใช้รายการในหัวข้อ 9 ตรวจ workflow ของตัวเองหรือของโครงการที่ใช้อยู่ จดว่าแต่ละ job ถือสิทธิ์อะไร และถ้าถูกเจาะจะเสียหายแค่ไหน
2. ตรวจ [`demo-ci.yml`](../../.github/workflows/demo-ci.yml) ด้วยรายการเดียวกัน ข้อไหนไม่ผ่าน
3. ใน repo ทดลอง ทำ workflow ที่พิมพ์ชื่อ PR แบบอันตราย เปิด PR ชื่อ `"; id; "` ดูผล แล้วแก้
4. **ทำให้พัง:** ใส่ secret ปลอม แล้วหาวิธีทำให้โผล่ใน log สามวิธีที่ไม่ใช่การแบ่งครึ่ง
5. **โจทย์ซ่อม:** หาจุดผิดให้ครบห้าจุด

   ```yaml
   on: [pull_request_target]
   permissions: write-all
   jobs:
     check:
       runs-on: ubuntu-latest
       steps:
         - uses: actions/checkout@main
           with:
             ref: ${{ github.head_ref }}
         - run: |
             npm install
             echo "ตรวจ ${{ github.event.pull_request.title }}"
           env:
             DEPLOY_KEY: ${{ secrets.DEPLOY_KEY }}
   ```

<details><summary>แนวตอบข้อ 2 และ 5</summary>

ข้อ 2: ผ่านเกือบหมด ที่ขาดคือ repo นี้ยังไม่มี Dependabot และ `CODEOWNERS`

ข้อ 5: `pull_request_target` คู่กับโค้ดของ PR, `write-all`, action ใช้ `@main`, ชื่อ PR อยู่ใน `run` โดยตรง, `DEPLOY_KEY` อยู่ในขั้นที่รัน `npm install` ของคนนอก แก้ด้วย `pull_request`, `contents: read`, SHA, ส่งชื่อผ่าน `env` และลบ `DEPLOY_KEY`
</details>

## เช็กความเข้าใจ

1. ทำไมส่งค่าผ่าน `env:` จึงกัน script injection ได้
2. เขียน `@v7.0.1` กับเขียน SHA ต่างกันอย่างไร
3. test ใน PR จาก fork เห็น secret เป็นค่าว่าง ควรเปลี่ยนไปใช้ `pull_request_target` ไหม
4. log ปิดความลับเป็น `***` แล้ว ยังต้องระวังอะไร
5. OIDC ดีกว่า key ใน secret อย่างไร

<details><summary>เฉลย</summary>

1. shell ได้รับเป็นค่าของตัวแปร ไม่ตีความเป็นคำสั่ง ส่วน `${{ }}` ใน `run` ถูกแทนลงในตัว script ก่อน
2. tag ย้ายได้ SHA ย้ายไม่ได้
3. ไม่ ให้แยก test ที่ต้องใช้ secret ไปรันหลัง merge หรือบน branch ในทีม
4. ค่าที่ถูกตัดแบ่งหรือแปลงรูปยังหลุดได้ และคนที่แก้ workflow ได้ส่งค่าออกไปข้างนอกได้โดยไม่ต้องผ่าน log
5. ไม่มีค่าถาวรให้ขโมย หมดอายุเอง และผูกกับ repo กับ branch
</details>

## อ่านต่อ

- [Secure use reference](https://docs.github.com/en/actions/reference/security/secure-use) อ่านให้ครบหนึ่งรอบ
- [Securely using pull_request_target](https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target)
- [GitHub Security Lab: Preventing pwn requests](https://securitylab.github.com/resources/github-actions-preventing-pwn-requests/)

[← 5.6](6-deploy.md) · [ถัดไป: 5.8 แก้ปัญหา pipeline →](8-debug.md)
