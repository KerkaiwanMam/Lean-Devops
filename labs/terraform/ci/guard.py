#!/usr/bin/env python3
"""หยุด pipeline ถ้า plan จะลบหรือสร้างทรัพยากรใหม่แทนของเดิม

ใช้: terraform show -json tfplan | guard.py [address ที่อนุญาตให้ลบ...]
"""

import json
import sys


def main():
    allowed = set(sys.argv[1:])
    blocked = []
    for change in json.load(sys.stdin).get("resource_changes", []):
        actions = change["change"]["actions"]
        if "delete" in actions and change["address"] not in allowed:
            kind = "สร้างใหม่แทนของเดิม" if "create" in actions else "ลบ"
            blocked.append(f"{kind}: {change['address']}")
    if blocked:
        print("ต้องให้คนอนุมัติก่อน:", *sorted(blocked), sep="\n  ")
        return 1
    print("ไม่มีการลบ")
    return 0


if __name__ == "__main__":
    sys.exit(main())
