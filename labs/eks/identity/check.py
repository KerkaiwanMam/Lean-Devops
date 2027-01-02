#!/usr/bin/env python3
"""ทำหน้าที่แทน AWS STS: ดูว่า token ของ Pod ใบนี้สวม role ที่มี trust policy นี้ได้ไหม (ตอน 8.15)

ใช้: ./check.py trust.json token.txt jwks.json
ตรวจ 4 อย่างเหมือน STS: ลายเซ็น วันหมดอายุ ผู้ออก และเงื่อนไขใน trust policy
ตัวย่อเพื่อการเรียน รองรับเฉพาะ StringEquals กับ StringLike
"""
import base64, fnmatch, hashlib, json, sys, time

SHA256_PREFIX = bytes.fromhex("3031300d060960864801650304020105000420")


def decode(part):
    return base64.urlsafe_b64decode(part + "=" * (-len(part) % 4))


def signed_by(token, jwks):
    """RS256: ใช้ public key อย่างเดียว AWS จึงไม่ต้องรู้ความลับของ cluster เลย"""
    head, body, signature = token.split(".")
    kid = json.loads(decode(head))["kid"]
    key = next((k for k in jwks["keys"] if k["kid"] == kid), None)
    if key is None:
        return False
    n, e = (int.from_bytes(decode(key[x]), "big") for x in "ne")
    size = (n.bit_length() + 7) // 8
    digest = SHA256_PREFIX + hashlib.sha256(f"{head}.{body}".encode()).digest()
    want = b"\0\1" + b"\xff" * (size - len(digest) - 3) + b"\0" + digest
    return pow(int.from_bytes(decode(signature), "big"), e, n).to_bytes(size, "big") == want


def refuse(claims, statement):
    """เหตุผลที่ไม่ผ่าน ว่าง = ผ่าน"""
    issuer = claims["iss"].removeprefix("https://")
    provider = statement["Principal"].get("Federated", "")
    if not provider.endswith(f":oidc-provider/{issuer}"):
        return [f"Principal คือ {provider or statement['Principal']} แต่ token ออกโดย {issuer}"]
    reasons = []
    for operator, conditions in statement.get("Condition", {}).items():
        for key, allowed in conditions.items():
            name = key.removeprefix(issuer + ":")
            got = claims.get(name, "")
            got = got if isinstance(got, list) else [got]
            allowed = allowed if isinstance(allowed, list) else [allowed]
            match = {"StringEquals": lambda a, b: a == b, "StringLike": fnmatch.fnmatchcase}[operator]
            if not any(match(g, a) for g in got for a in allowed):
                reasons.append(f"{name}: token มี {got} แต่ policy รับ {allowed} ({operator})")
    return reasons


def main(trust_file, token_file, jwks_file):
    token = open(token_file).read().strip()
    claims = json.loads(decode(token.split(".")[1]))
    for name in ("iss", "aud", "sub"):
        print(f"{name}: {claims.get(name)}")
    print(f"หมดอายุในอีก {int(claims['exp'] - time.time())} วินาที")

    statement = json.load(open(trust_file))["Statement"][0]
    if not signed_by(token, json.load(open(jwks_file))):
        problems = ["ลายเซ็นไม่ตรงกับ public key ของ cluster"]
    elif claims["exp"] < time.time():
        problems = ["หมดอายุแล้ว"]
    else:
        problems = refuse(claims, statement)
    conditions = json.dumps(statement.get("Condition", {}))
    if not problems and ":sub" not in conditions:
        print("อันตราย: ไม่มีเงื่อนไข sub  Pod ไหนใน cluster ก็สวม role นี้ได้")
    print("ผลลัพธ์: " + ("ไม่อนุญาต (AccessDenied)" if problems else "อนุญาต"))
    for problem in problems:
        print("  - " + problem)
    return 1 if problems else 0


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    sys.exit(main(*sys.argv[1:]))
