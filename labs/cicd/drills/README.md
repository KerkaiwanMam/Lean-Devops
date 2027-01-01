# โจทย์ซ่อม workflow

แต่ละข้อมี `broken.yml` ที่ใช้ไม่ได้ และ `fixed.yml` ที่แก้แล้ว log ทั้งหมดมาจากการรันจริงบน GitHub (1 มกราคม 2027)

**วิธีเล่น:** อ่านอาการ → เปิด `broken.yml` → เขียนสาเหตุลงกระดาษ → ค่อยเปิดเฉลย อย่าเปิด `fixed.yml` ก่อน

อยากรันเอง ให้คัดลอก `broken.yml` ไปไว้ใน `.github/workflows/` ของ repo ทดลอง เปลี่ยน `on: workflow_dispatch` เป็น `on: push` (ข้อ 1 ต้องมี `labs/demo` อยู่ใน repo)

| ข้อ | อาการ | ระดับ |
|---|---|---|
| [1](1/broken.yml) | แดง บอกว่าหา bash ไม่เจอ | ง่าย |
| [2](2/broken.yml) | แดง ไฟล์ที่เพิ่งสร้างหายไป | ง่าย |
| [3](3/broken.yml) | **เขียว** ทั้งที่ test พัง | กลาง |
| [4](4/broken.yml) | แดง บอกว่าไม่มีเวอร์ชัน 3.1 ทั้งที่ไฟล์เขียน 3.10 | กลาง |
| [5](5/broken.yml) | **เขียว** และ deploy จาก branch ที่ไม่ควร | ยาก |
| [6](6/broken.yml) | แดง ต่อ Redis ไม่ได้ | กลาง |

## ข้อ 1

```console
Successfully set up CPython (3.13.18)
##[error]An error occurred trying to start process '/usr/bin/bash' with working directory
'/home/runner/work/Lean-Devops/Lean-Devops/labs/demo'. No such file or directory
```

<details><summary>เฉลย</summary>

ไม่มี `actions/checkout` เครื่องว่างเปล่า จึงไม่มีโฟลเดอร์ `labs/demo` ที่ตั้งเป็น `working-directory` ข้อความพูดถึง bash แต่สิ่งที่ไม่มีคือโฟลเดอร์
</details>

## ข้อ 2

```console
cat: dist/index.html: No such file or directory
##[error]Process completed with exit code 1.
```

<details><summary>เฉลย</summary>

คนละ job คือคนละเครื่อง `needs` แค่จัดลำดับ ไม่ได้ส่งไฟล์ ต้องใช้ `upload-artifact` และ `download-artifact`
</details>

## ข้อ 3

```console
FAILED test_total.py::test_total - assert (1 + 1) == 3
1 failed in 0.01s
```

job ขึ้นสีเขียว

<details><summary>เฉลย</summary>

exit code ของ `pytest | tee` มาจาก `tee` เพิ่ม `shell: bash` ซึ่งเปิด `pipefail` ให้ **แก้แล้ว job นี้จะแดง และนั่นคือผลที่ถูกต้อง** เพราะ test พังจริง
</details>

## ข้อ 4

ไฟล์เขียนว่า `3.10` แต่ log บอกว่า

```console
Version 3.1 was not found in the local cache
##[error]The version '3.1' with architecture 'x64' was not found for Ubuntu 26.04.
```

<details><summary>เฉลย</summary>

YAML อ่าน `3.10` เป็นตัวเลข แล้วตัดศูนย์ท้าย เขียน `"3.10"` แล้วได้ `Python 3.10.22` ตามต้องการ ภาษาอื่นเจอเรื่องเดียวกัน เช่น Go `1.20` กลายเป็น `1.2`
</details>

## ข้อ 5

รันบน branch ทดลอง ได้ผลว่า

```console
กำลัง deploy production จาก refs/heads/claude/serene-carson-so3wpp
```

<details><summary>เฉลย</summary>

`if: ${{ A }} && ${{ B }}` กลายเป็นข้อความ `false && ...` ซึ่งไม่ว่าง จึงเป็นจริงเสมอ เขียน `if: A && B` โดยไม่มีเครื่องหมาย เวอร์ชันที่แก้แล้วถูกข้าม (skipped) บน branch เดียวกัน `actionlint` จับข้อนี้ได้
</details>

## ข้อ 6

```console
redis.exceptions.ConnectionError: Error -3 connecting to redis:6379. Temporary failure in name resolution.
```

<details><summary>เฉลย</summary>

step รันบน runner ซึ่งอยู่นอกเครือข่ายของ Docker ชื่อ `redis` จึงไม่มี ต้องเปิด `ports` แล้วต่อ `localhost` และควรมี healthcheck เพื่อรอให้พร้อม
</details>

บทเรียน: [5.8 แก้ปัญหา pipeline](../../../lessons/cicd/8-debug.md)
