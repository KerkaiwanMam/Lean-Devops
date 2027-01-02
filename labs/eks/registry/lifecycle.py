#!/usr/bin/env python3
"""ลองกฎลบ image ของ ECR กับรายการตัวอย่าง ก่อนใช้กับของจริง (ตอน 8.13)

ใช้: ./lifecycle.py <policy.json> [images.json]
จบด้วย 1 ถ้ากฎลบ image ที่กำลังใช้งานอยู่
ของจริงให้ใช้ aws ecr start-lifecycle-policy-preview ซึ่ง AWS คำนวณจาก image จริงใน repository
"""
import fnmatch, json, pathlib, sys


def matches(tags, selection):
    """image เข้าข่ายกฎนี้ไหม ดูจาก tag อย่างเดียว"""
    status = selection["tagStatus"]
    if status == "untagged":
        return not tags
    if status == "any":
        return True
    wanted = [p + "*" for p in selection.get("tagPrefixList", [])] + selection.get("tagPatternList", [])
    # ใส่หลายคำในกฎเดียว = ต้องมีครบทุกคำ ไม่ใช่คำใดคำหนึ่ง
    return bool(tags) and all(any(fnmatch.fnmatchcase(t, w) for t in tags) for w in wanted)


def evaluate(policy, images):
    """คืน {ชื่อ image: เลขกฎที่ลบ}"""
    expired, claimed = {}, set()
    for rule in sorted(policy["rules"], key=lambda r: r["rulePriority"]):
        selection = rule["selection"]
        group = sorted((i for i in images if matches(i["tags"], selection)), key=lambda i: i["days"])
        if selection["countType"] == "imageCountMoreThan":
            doomed = group[selection["countNumber"]:]
        elif selection["countType"] == "sinceImagePushed":
            doomed = [i for i in group if i["days"] > selection["countNumber"]]
        else:
            sys.exit(f"ตัวจำลองยังไม่รองรับ {selection['countType']}")
        for image in doomed:
            # image ที่เข้าข่ายกฎเลขน้อยกว่าแล้ว กฎนี้ลบไม่ได้
            if image["digest"] not in claimed:
                expired[image["digest"]] = rule["rulePriority"]
        claimed |= {i["digest"] for i in group}
    return expired


def main(policy_file, images_file):
    policy, images = (json.loads(pathlib.Path(f).read_text()) for f in (policy_file, images_file))
    expired = evaluate(policy, images)
    broken = 0
    for image in sorted(images, key=lambda i: i["days"]):
        rule = expired.get(image["digest"])
        used = image.get("used_by", "")
        broken += bool(rule and used)
        print(f"{'ลบ กฎ ' + str(rule) if rule else 'เก็บ':<9} {image['days']:>3} วัน  {', '.join(image['tags']) or '(ไม่มี tag)':<14}"
              + (f" <- {used} ใช้อยู่" if used else ""))
    print(f"\nเก็บ {len(images) - len(expired)} ลบ {len(expired)}"
          + (f"  อันตราย: ลบ image ที่ใช้งานอยู่ {broken} ตัว" if broken else ""))
    return 1 if broken else 0


if __name__ == "__main__":
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2] if len(sys.argv) == 3 else pathlib.Path(__file__).with_name("images.json")))
