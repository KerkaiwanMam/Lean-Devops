#!/usr/bin/env python3
"""หยุด pipeline ถ้า plan จะลบหรือสร้างทรัพยากรใหม่แทนของเดิม

ใช้: terraform show -json tfplan | guard.py
ตั้งใจลบจริง: เพิ่ม address ลงใน allow-delete.txt ใน PR เดียวกัน แล้วเอาออกหลัง apply
"""

import json
import pathlib
import sys

ALLOW_FILE = pathlib.Path(__file__).with_name("allow-delete.txt")


def main():
    allowed = {line.strip() for line in ALLOW_FILE.read_text(encoding="utf-8").splitlines()}
    blocked = []
    for change in json.load(sys.stdin).get("resource_changes", []):
        actions = change["change"]["actions"]
        if "delete" in actions and change["address"] not in allowed:
            kind = "สร้างใหม่แทนของเดิม" if "create" in actions else "ลบ"
            blocked.append(f"{kind}: {change['address']}")
    if blocked:
        print("ต้องเพิ่มใน allow-delete.txt ก่อน ถ้าตั้งใจ:", *sorted(blocked), sep="\n  ")
        return 1
    print("ไม่มีการลบ")
    return 0


if __name__ == "__main__":
    sys.exit(main())
