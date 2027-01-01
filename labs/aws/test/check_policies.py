"""เทียบเฉลย quiz กับตัวประเมิน policy ของ moto (ไม่รองรับ Condition จึงข้ามข้อ region)"""

from pathlib import Path

from moto.iam.access_control import IAMPolicy, PermissionResult

iam = Path(__file__).parent.parent / "iam"
checked = skipped = 0
for line in (iam / "cases.txt").read_text().splitlines():
    if line.startswith("#"):
        continue
    name, action, resource, region, expected = line.split("|")
    if region != "-":
        skipped += 1
        continue
    policy = IAMPolicy((iam / "cases" / f"{name}.json").read_text())
    allowed = policy.is_action_permitted(action, resource) is PermissionResult.PERMITTED
    assert allowed == (expected == "allowed"), line
    checked += 1
print(f"ok: ตรง {checked} ข้อ ข้าม {skipped} ข้อ")
