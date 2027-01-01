# 3.2 Branch, merge, rebase และทำงานเป็นทีม

**จบตอนนี้ทำได้:** เลือก merge หรือ rebase ได้ถูก แก้ conflict โดยไม่เดา และส่ง PR ที่คนอื่นอยาก review

## Merge กับ rebase

เริ่มจากสถานการณ์เดียวกัน `main` เดินไป C ส่วนเราทำ X และ Y

```text
ก่อน            A──B──C        main
                   └──X──Y    feature

merge           A──B──C──M     M มี parent สองตัว
                   └──X──Y─┘

rebase          A──B──C──X'──Y'   X' และ Y' เป็น commit ใหม่
```

| | merge | rebase |
|---|---|---|
| ประวัติ | ตามที่เกิดจริง | เส้นตรง อ่านง่าย |
| รหัส commit เดิม | คงอยู่ | **เปลี่ยนหมด** |
| แก้ conflict | ครั้งเดียว | อาจต้องแก้ทีละ commit |
| ใช้กับ | รวมงานเข้า `main` | อัปเดต branch ของเราเองก่อนส่ง |

**กฎข้อเดียว: อย่า rebase commit ที่คนอื่นอาจใช้ต่อแล้ว** รหัสเปลี่ยน งานเขาจะชนกับของเราทั้งหมด ([Pro Git: Rebasing](https://git-scm.com/book/en/v2/Git-Branching-Rebasing))

ถ้า rebase branch ของตัวเองที่เคย push ไปแล้ว ต้อง push ทับ ให้ใช้

```bash
git push --force-with-lease
```

ตัวนี้จะหยุดถ้ามีคน push เพิ่มโดยที่เรายังไม่เห็น ต่างจาก `--force` ที่ทับทุกอย่าง

**Fast-forward** คือกรณีที่ `main` ไม่ได้ขยับเลย Git จึงแค่เลื่อนป้ายไปข้างหน้า ไม่ต้องสร้าง merge commit

### ปุ่ม merge บน GitHub สามแบบ

| ปุ่ม | ผล | เหมาะกับ |
|---|---|---|
| Create a merge commit | เก็บทุก commit | อยากเห็นประวัติละเอียด |
| **Squash and merge** | รวมเป็น commit เดียว | PR เล็ก ย้อนทั้ง PR ได้ด้วย commit เดียว |
| Rebase and merge | เรียงต่อเป็นเส้นตรง | แต่ละ commit ตั้งใจเขียนมาดี |

## แก้ conflict โดยไม่เดา

Conflict ไม่ใช่ความผิดพลาด แค่สองคนแก้ที่เดียวกันและ Git ไม่ตัดสินแทน ตั้งค่านี้ก่อน จะเห็น **ต้นฉบับ** ด้วย

```bash
git config --global merge.conflictStyle zdiff3
```

```text
<<<<<<< HEAD
port=8000
log=debug
||||||| fdb4ddd
port=8080
log=info
=======
port=9090
log=info
>>>>>>> feature
```

อ่านสามช่อง: บนคือของเรา กลางคือต้นฉบับ ล่างคือของเขา แล้วถามว่า **แต่ละฝั่งตั้งใจเปลี่ยนอะไร** เราเปลี่ยนทั้ง port และ log เขาเปลี่ยนแค่ port คำตอบที่ถูกน่าจะเป็น `log=debug` ส่วน port ต้องไปถาม เพราะสองคนตั้งใจไม่เหมือนกัน

```bash
git status                # ไฟล์ไหนชน
# แก้ไฟล์ ลบเครื่องหมาย <<< ||| === >>> ให้หมด
git add app.conf
git commit                # ถ้ากำลัง rebase ใช้ git rebase --continue
git merge --abort         # งงแล้ว กลับไปก่อนเริ่ม  (rebase ใช้ git rebase --abort)
```

ระหว่าง rebase ฝั่งจะ **สลับกัน** HEAD คือ branch ปลายทาง ไม่ใช่งานของเรา

รัน test หลังแก้ทุกครั้ง Git รู้แค่ว่าตัวอักษรไม่ชน ไม่ได้รู้ว่าโค้ดยังถูก

ลด conflict ได้ด้วย PR เล็ก และดึง `main` มารวมทุกวัน

## รูปแบบการใช้ branch

| | GitHub Flow | Trunk-based | Gitflow |
|---|---|---|---|
| branch ถาวร | `main` | `main` | `main`, `develop` |
| อายุ branch งาน | ไม่กี่วัน | ไม่เกินวัน | หลายวันถึงสัปดาห์ |
| เหมาะกับ | ทีมเว็บทั่วไป | ทีมที่ test แข็งแรง | ซอฟต์แวร์ที่ดูแลหลายเวอร์ชันพร้อมกัน |

ผู้คิด Gitflow เขียนเพิ่มเองว่าทีมที่ส่งของต่อเนื่องควรใช้แบบที่ง่ายกว่า เช่น GitHub Flow ([nvie](https://nvie.com/posts/a-successful-git-branching-model/)) ส่วน DORA แนะนำให้มี branch ที่ยังทำอยู่ไม่เกินสาม และรวมเข้า trunk อย่างน้อยวันละครั้ง ([DORA](https://dora.dev/capabilities/trunk-based-development/))

เริ่มจาก **GitHub Flow**:

```bash
git switch main && git pull
git switch -c fix/login-timeout
# แก้ แล้ว commit
git push -u origin fix/login-timeout
# เปิด PR → CI ผ่าน → review → merge → ลบ branch
```

## Commit และ PR ที่ดี

```text
เพิ่ม timeout 5 วินาทีตอนเรียกระบบจ่ายเงิน

เดิมไม่มี timeout เมื่อระบบปลายทางค้าง request ของเราค้างตามจนเต็ม
เลือก 5 วินาทีเพราะ 99% ของคำขอปกติเสร็จใน 2 วินาที
```

- บรรทัดแรกบอก **ทำอะไร** ส่วนเนื้อหาบอก **ทำไม** โค้ดบอกได้แล้วว่าทำอย่างไร
- หนึ่ง commit หนึ่งเรื่อง ย้อนกลับได้โดยไม่กระทบเรื่องอื่น
- PR เล็ก อ่านจบใน 15 นาที บอกวิธีทดสอบ และผลถ้าต้องย้อนกลับ
- ตอน review ถามก่อนสั่ง และแยกให้ชัดว่าอะไรต้องแก้ อะไรเป็นความชอบ

บางทีมใช้ [Conventional Commits](https://www.conventionalcommits.org/) เช่น `fix:` และ `feat:` เพื่อให้เครื่องออกเลขเวอร์ชันเอง

## Lab

สร้าง repo ฝึก

```bash
labs/git/make-lab.sh ~/git-lab
```

1. `1-conflict`: merge `feature` เข้า `main` ให้ได้ `log=debug` และ `port=9090`
2. ทำซ้ำใน repo ใหม่ด้วย `git rebase main` จาก `feature` แล้วเทียบ `git log --graph --oneline --all`
3. เปิด PR กับ repo ของตัวเอง เขียนคำอธิบายให้คนที่ไม่รู้เรื่องเข้าใจใน 1 นาที
4. **ทำให้พัง:** rebase branch ที่ push แล้ว จากนั้น `git push` ธรรมดา อ่าน error แล้วอธิบายว่าทำไมไม่ควรแก้ด้วย `git pull` ทันที

## เช็กความเข้าใจ

1. ทำไม rebase แล้วรหัส commit เปลี่ยนทั้งที่เนื้อหาเหมือนเดิม
2. `--force-with-lease` ปลอดภัยกว่า `--force` อย่างไร
3. merge ผ่านโดยไม่มี conflict แปลว่าโค้ดใช้ได้แน่ไหม

<details><summary>เฉลย</summary>

1. รหัสคำนวณจาก parent ด้วย parent เปลี่ยนรหัสจึงเปลี่ยน
2. หยุดเมื่อ branch บน server ไม่ตรงกับที่เราเห็นล่าสุด จึงไม่ทับงานคนอื่นโดยไม่รู้ตัว
3. ไม่แน่ เช่น คนหนึ่งเปลี่ยนชื่อ function อีกคนเรียกชื่อเดิมในไฟล์อื่น ต้องรัน test

Lab ข้อ 4: `pull` จะรวม commit ชุดเก่ากลับมา ได้งานซ้ำสองชุด
</details>

[← 3.1](1-internals.md) · [ถัดไป: 3.3 กู้งานและแก้ปัญหา →](3-recover.md)
