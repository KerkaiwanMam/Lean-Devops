# 3.1 Git ทำงานอย่างไรข้างใน

**จบตอนนี้ทำได้:** อธิบายได้ว่าแต่ละคำสั่งขยับอะไร จึงไม่ต้องท่องจำ และไม่กลัวว่างานจะหาย

## Git เก็บอะไร

Git คือที่เก็บของที่ตั้งชื่อตาม **เนื้อหา** ใส่เนื้อหาเดิมจะได้รหัสเดิมเสมอ

```bash
echo -n "hello" | git hash-object --stdin
# b6fc4c620b67d95f953a5c1c1230aaab5db5a1b0   ใครรันก็ได้เลขนี้
```

| ชนิด | เก็บอะไร | เหมือนกับ |
|---|---|---|
| **blob** | เนื้อหาไฟล์ ไม่มีชื่อ | หน้ากระดาษ |
| **tree** | ชื่อไฟล์ และชี้ไป blob | สารบัญ |
| **commit** | ชี้ไป tree, commit ก่อนหน้า, ผู้เขียน, ข้อความ | รูปถ่ายของทั้งโปรเจกต์ |

```mermaid
flowchart RL
  C2[commit B] -->|parent| C1[commit A]
  C2 --> T2[tree] --> B1[blob app.py]
  T2 --> B3[blob README ใหม่]
  C1 --> T1[tree] --> B1
  T1 --> B2[blob README เก่า]
  M([main]) --> C2
  H([HEAD]) --> M
```

`app.py` ไม่เปลี่ยน สอง commit จึงชี้ blob เดียวกัน เก็บแบบ snapshot ได้โดยไม่เปลืองที่

ดูของจริงใน repo ไหนก็ได้:

```bash
git cat-file -p HEAD             # tree, parent, author, ข้อความ
git cat-file -p 'HEAD^{tree}'    # รายชื่อไฟล์
git cat-file -p HEAD:README.md   # เนื้อหาไฟล์
```

รหัสของ commit คำนวณจากทุกอย่างรวมถึง parent **แก้ commit เก่าหนึ่งตัว ทุกตัวหลังจากนั้นเปลี่ยนรหัสหมด** จำข้อนี้ไว้ จะเข้าใจ rebase ทันที ([Pro Git: Git Objects](https://git-scm.com/book/en/v2/Git-Internals-Git-Objects))

## Branch คือป้ายชื่อ

```bash
cat .git/HEAD                # ref: refs/heads/main
git rev-parse main           # รหัส commit ที่ป้ายนี้ชี้อยู่
```

- **branch** คือป้ายที่ชี้ commit หนึ่งตัว สร้างกี่อันก็แทบไม่กินที่
- **HEAD** คือ "ตอนนี้เราอยู่ตรงไหน" ปกติชี้ไปที่ branch
- **commit ใหม่** ทำให้ป้ายที่ HEAD ชี้อยู่เลื่อนตาม
- **tag** คือป้ายที่ไม่เลื่อน ใช้กับเวอร์ชัน
- **`origin/main`** คือ "main บน GitHub *เท่าที่เรารู้ล่าสุด*" อัปเดตเมื่อ `git fetch`

**detached HEAD** คือ HEAD ชี้ commit ตรง ๆ ไม่ผ่าน branch ยัง commit ได้ แต่ไม่มีป้ายตาม ถ้าย้ายไปที่อื่นจะหาทางกลับยาก แก้ด้วย `git switch -c ชื่อใหม่`

## สามพื้นที่

```text
working tree  ──git add──►  staging (index)  ──git commit──►  repository (HEAD)
ไฟล์ที่เห็น                    สิ่งที่จะอยู่ใน commit ถัดไป           ประวัติ
```

```bash
git diff             # working tree เทียบ staging
git diff --staged    # staging เทียบ commit ล่าสุด  ดูก่อน commit ทุกครั้ง
git add -p           # เลือกทีละส่วน แยกงานสองเรื่องในไฟล์เดียวเป็นสอง commit
```

`reset` คือการย้อนสามพื้นที่นี้ทีละขั้น ([Pro Git: Reset Demystified](https://git-scm.com/book/en/v2/Git-Tools-Reset-Demystified))

| คำสั่ง | ย้ายป้าย | ล้าง staging | ล้างไฟล์ | ผลกับงานใน commit นั้น |
|---|---|---|---|---|
| `git reset --soft HEAD~1` | ✓ | | | อยู่ใน staging พร้อม commit ใหม่ |
| `git reset HEAD~1` (mixed) | ✓ | ✓ | | อยู่ในไฟล์ แต่ยังไม่ `add` |
| `git reset --hard HEAD~1` | ✓ | ✓ | ✓ | หายจากไฟล์ |

**`--hard` ทิ้งงานที่ยังไม่ commit แบบกู้ไม่ได้** ส่วนงานที่ commit แล้วยังกู้ได้ (ตอน 3.3)

## fetch กับ pull

- `git fetch` ดาวน์โหลดและเลื่อน `origin/main` ไม่แตะงานเรา ปลอดภัยเสมอ
- `git pull` คือ fetch แล้ว merge หรือ rebase ต่อทันที

ไม่แน่ใจให้ fetch แล้วดูก่อน

```bash
git fetch
git log --oneline HEAD..origin/main   # เขามีอะไรที่เราไม่มี
git log --oneline origin/main..HEAD   # เรามีอะไรที่เขาไม่มี
```

## Lab

1. สร้าง repo ใหม่ commit สองครั้ง แล้วไล่ `cat-file` จาก commit ไปจนถึงเนื้อหาไฟล์ วาดเป็นภาพ
2. สร้าง branch แล้วดูว่าใน `.git/refs/heads` มีอะไรเพิ่ม
3. ลอง reset ทั้งสามแบบกับ commit เดียวกัน ดู `git status` ทุกครั้ง กลับมาที่เดิมด้วย `git reset --hard ORIG_HEAD`
4. **ทำให้พัง:** `git switch --detach HEAD~1` commit หนึ่งครั้ง กลับไป `main` แล้วตามหา commit นั้น

## เช็กความเข้าใจ

1. สร้าง branch 100 อันทำให้ repo ใหญ่ขึ้นไหม
2. `origin/main` กับ `main` บน GitHub ต่างกันได้อย่างไร
3. commit ผิดข้อความ ยังไม่ push อยากแก้ใหม่โดยงานอยู่ครบ ใช้อะไร

<details><summary>เฉลย</summary>

1. แทบไม่ เพราะเป็นแค่ป้ายชี้ commit
2. ของเราเป็นภาพตอน fetch ล่าสุด มีคน push หลังจากนั้นก็ไม่ตรงแล้ว
3. `git commit --amend` หรือ `git reset --soft HEAD~1` แล้ว commit ใหม่
</details>

[← บท 3](../03-git-python.md) · [ถัดไป: 3.2 Branch, merge และ rebase →](2-branch-merge.md)
