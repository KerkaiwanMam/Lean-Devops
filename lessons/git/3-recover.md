# 3.3 กู้งานและแก้ปัญหาด้วย Git

**จบตอนนี้ทำได้:** กู้ commit ที่คิดว่าหายไปแล้ว หาว่า commit ไหนทำระบบพัง และรับมือเมื่อความลับหลุดขึ้น repo

## ย้อนกลับ: เลือกให้ถูกตัว

ถามข้อเดียวก่อน **push ไปแล้วหรือยัง**

| อยากทำ | ยังไม่ push | push แล้ว |
|---|---|---|
| แก้ข้อความ commit ล่าสุด | `git commit --amend` | `git revert` หรือปล่อยไว้ |
| ยกเลิก commit | `git reset --soft HEAD~1` | `git revert <sha>` |
| ทิ้งการแก้ในไฟล์ | `git restore <ไฟล์>` | |
| เอาออกจาก staging | `git restore --staged <ไฟล์>` | |
| พักงานไว้ก่อน | `git stash push -u -m "ชื่อ"` แล้ว `git stash pop` | |
| เอา commit เดียวไปอีก branch | `git cherry-pick <sha>` | `git cherry-pick <sha>` |

`revert` สร้าง commit ใหม่ที่หักล้างของเดิม ประวัติไม่เปลี่ยน จึงปลอดภัยกับ branch ที่ใช้ร่วมกัน ถ้า revert merge commit ต้องระบุ `-m 1` เพื่อบอกว่าจะเก็บฝั่งไหน

`git restore` ทิ้งงานที่ยังไม่ commit **กู้ไม่ได้**

## Reflog: ตาข่ายนิรภัย

Git จดทุกที่ที่ HEAD เคยอยู่ commit ที่ไม่มีป้ายชี้แล้วยังอยู่ในเครื่องอีกพักหนึ่ง

```bash
git reflog
# 5599851 HEAD@{0}: reset: moving to HEAD~1
# 036754a HEAD@{1}: commit: งานสำคัญ          ← อยู่นี่
git switch -c rescue 036754a
```

- สร้าง branch ใหม่ก่อน อย่าเพิ่ง reset ทับ จะได้ดูให้แน่ใจ
- มีเฉพาะ **ในเครื่องเรา** clone ใหม่จะไม่มี
- ใช้ได้กับงานที่ **เคย commit** เท่านั้น จึงควร commit บ่อย ๆ บน branch ตัวเอง
- ค่าเริ่มต้นเก็บ 30 วันสำหรับ commit ที่ไม่มีอะไรชี้ถึงแล้ว ([git reflog](https://git-scm.com/docs/git-reflog))

## Bisect: หา commit ที่ทำพัง

มี 40 commit ตัวไหนทำพัง ไล่ทีละตัวช้า bisect แบ่งครึ่งไปเรื่อย ๆ ใช้แค่ 5–6 ครั้ง

```bash
cd ~/git-lab/3-bisect
git bisect start HEAD good      # HEAD พัง ส่วน good (tag) ยังดี
git bisect run sh test.sh       # รัน test ให้เองทุกจุด
git bisect reset                # กลับที่เดิม
```

`run` ดู exit code 0 คือดี อย่างอื่นคือพัง ใช้ 125 เมื่ออยากข้าม commit ที่ build ไม่ได้

จะใช้ได้ดีก็ต่อเมื่อ commit เล็กและทุกตัวรันได้ เป็นอีกเหตุผลที่ไม่ควรทำ commit ใหญ่

## สืบประวัติ

```bash
git log --oneline -- path/file          # commit ที่แตะไฟล์นี้
git log -p -S 'API_KEY'                 # commit ที่เพิ่มหรือลบคำนี้
git blame -w path/file                  # แต่ละบรรทัดมาจาก commit ไหน
git show <sha>                          # commit นั้นทำอะไร
git diff v1.0..v1.1 --stat              # สองเวอร์ชันต่างกันตรงไหน
```

ใช้ `blame` เพื่อหา **เหตุผล** จากข้อความ commit ไม่ใช่เพื่อหาคนผิด

## ความลับหลุดขึ้น repo

ลบไฟล์แล้ว commit ใหม่ **ไม่ช่วย** ดูได้จาก `5-leaked-secret` ใน lab ค่ายังอยู่ใน `git log -p`

1. **ยกเลิกความลับนั้นทันที** ที่ผู้ให้บริการ แล้วออกใหม่ ทำก่อนทุกอย่าง
2. **ตรวจการใช้งาน** ว่ามีใครใช้ไปแล้วหรือยัง
3. **ล้างประวัติเมื่อจำเป็น** GitHub บอกว่าถ้ายกเลิกความลับแล้ว มักไม่จำเป็นต้องเขียนประวัติใหม่ เพราะรบกวนทุกคนและสำเนาอื่นยังมีอยู่ ([GitHub](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository))
4. **ป้องกันครั้งหน้า** ใส่ `.env` ใน `.gitignore`, เปิด push protection บน GitHub และตรวจใน CI

ถ้าต้องล้างประวัติจริง ใช้ [git-filter-repo](https://github.com/newren/git-filter-repo) บน clone ใหม่ แจ้งทีมก่อน แล้วทุกคนต้อง clone ใหม่

```bash
git filter-repo --invert-paths --path .env
```

## แก้สถานการณ์

| สถานการณ์ | ทำอย่างไร |
|---|---|
| commit ลง `main` แทน branch | `git switch -c feature/x` แล้ว `git branch -f main origin/main` |
| push ไม่ได้ `non-fast-forward` | มีคน push ก่อน ให้ `git fetch` ดู แล้ว rebase หรือ merge |
| merge ผิดแต่ยังไม่ push | `git reset --hard ORIG_HEAD` ถ้าไม่มีงานค้าง |
| `.gitignore` ไม่ทำงาน | ไฟล์ถูกติดตามอยู่แล้ว ใช้ `git rm --cached <ไฟล์>` |
| ไฟล์ใหญ่จน push ไม่ผ่าน | เอาออกจาก commit ที่ยังไม่ push แล้วใช้ Git LFS หรือเก็บที่อื่น |
| script ใช้บน Linux ไม่ได้หลังแก้บน Windows | ใส่ `*.sh text eol=lf` ใน `.gitattributes` |

## Lab

ใช้ repo จาก `labs/git/make-lab.sh`

1. `2-lost-commit`: กู้ "งานสำคัญ 3 ชั่วโมง" กลับมา
2. `3-bisect`: หา commit ที่ทำ `add.sh` พัง ทั้งแบบทำเองและแบบ `run`
3. `4-wrong-branch`: ย้าย commit ล่าสุดไป `feature/login` โดย `main` กลับไปเหมือนเดิม repo นี้ไม่มี `origin` ให้คิดว่าจะใช้อะไรแทน
4. `5-leaked-secret`: หาว่า key หลุดใน commit ไหน แล้วเขียนขั้นตอนรับมือของคุณ
5. **ทำให้พัง:** `git reset --hard` ขณะมีงานที่ยังไม่ commit แล้วลองกู้ เพื่อรู้ขีดจำกัดของ reflog

## เช็กความเข้าใจ

1. branch ถูกลบไปโดยไม่ได้ merge กู้ได้ไหม
2. ทำไมต้องยกเลิก key ก่อนล้างประวัติ
3. 1,000 commit ใช้ bisect ประมาณกี่ครั้ง

<details><summary>เฉลย</summary>

1. ได้ ถ้าเคยอยู่ในเครื่องเรา หารหัสจาก `git reflog` แล้วสร้าง branch ใหม่
2. ล้างแล้วก็ยังมีคนที่ clone หรือ copy ไว้ key ที่ยกเลิกแล้วเท่านั้นที่ใช้ไม่ได้จริง
3. ประมาณ 10 ครั้ง เพราะ 2 ยกกำลัง 10 คือ 1,024

Lab ข้อ 1: `git reset --hard HEAD@{1}` · ข้อ 2: งานชิ้นที่ 27 · ข้อ 3: `git switch -c feature/login` แล้ว `git branch -f main main~1`
</details>

[← 3.2](2-branch-merge.md) · [กลับบท 3: Python และ lab](../03-git-python.md#python-สำหรับงาน-devops) · [บท 4 Docker →](../04-containers.md)
