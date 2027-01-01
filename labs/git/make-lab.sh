#!/usr/bin/env bash
# สร้าง repo ฝึก Git 5 โจทย์  ใช้: ./make-lab.sh [โฟลเดอร์ปลายทาง]
set -euo pipefail

dest="${1:-$HOME/git-lab}"
if [[ -e "$dest" ]]; then
  echo "มี $dest อยู่แล้ว ระบุชื่ออื่น หรือลบเองก่อน" >&2
  exit 1
fi
mkdir -p "$dest"
dest="$(cd "$dest" && pwd)"

new_repo() {
  git init --quiet --initial-branch=main "$dest/$1"
  cd "$dest/$1"
  git config user.name "Git Lab"
  git config user.email "lab@example.com"
  git config commit.gpgsign false
}
save() { git add --all && git commit --quiet --message "$1"; }

# 1: conflict
new_repo 1-conflict
printf 'port=8080\nlog=info\n' > app.conf; save "เพิ่ม config"
git switch --quiet --create feature
printf 'port=9090\nlog=info\n' > app.conf; save "เปลี่ยน port เป็น 9090"
git switch --quiet main
printf 'port=8000\nlog=debug\n' > app.conf; save "เปลี่ยน port เป็น 8000 และเปิด debug"

# 2: commit หาย
new_repo 2-lost-commit
echo "v1" > notes.txt; save "เริ่มต้น"
echo "งานสำคัญ 3 ชั่วโมง" >> notes.txt; save "งานสำคัญ"
git reset --quiet --hard HEAD~1

# 3: หา commit ที่ทำพัง
new_repo 3-bisect
for i in $(seq 1 40); do
  result=5; if (( i >= 27 )); then result=6; fi
  printf '#!/bin/sh\necho %s\n' "$result" > add.sh
  # shellcheck disable=SC2016 # ตั้งใจเขียน $( ) ลงไฟล์ตามตัวอักษร
  printf '#!/bin/sh\n[ "$(sh add.sh)" = 5 ]\n' > test.sh
  echo "$i" > version; save "งานชิ้นที่ $i"
  if (( i == 1 )); then git tag good; fi
done

# 4: commit ผิด branch
new_repo 4-wrong-branch
echo base > file.txt; save "เริ่มต้น"
echo login > login.txt; save "เพิ่มหน้า login (ควรอยู่ใน feature/login)"

# 5: commit ความลับ
new_repo 5-leaked-secret
echo "app" > app.txt; save "เริ่มต้น"
echo "API_KEY=fake-key-for-practice" > .env; save "เพิ่ม config"
git rm --quiet .env; save "ลบ .env"
echo "app v2" > app.txt; save "อัปเดต"

echo "สร้างแล้วที่ $dest"
