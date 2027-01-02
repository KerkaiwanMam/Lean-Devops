#!/usr/bin/env python3
"""นำไฟล์ .apkg ที่ build แล้วเข้า Anki ตัวจริง (package anki บน PyPI คือแกนเดียวกับโปรแกรม)

ใช้: python test/anki_import.py   จากโฟลเดอร์ site หลัง npm run build
"""
import json
import re
import sqlite3
import tempfile
import zipfile
from pathlib import Path

from anki.collection import Collection, ImportAnkiPackageOptions, ImportAnkiPackageRequest

DIST = Path("dist")
index = json.loads((DIST / "search.json").read_text())
expected = {
    "lean-devops-glossary": sum(e["k"] == "term" for e in index),
    "lean-devops-interview": sum(e["k"] == "question" for e in index),
}


def load(col, path):
    options = ImportAnkiPackageOptions(merge_notetypes=True, with_scheduling=False)
    return col.import_anki_package(ImportAnkiPackageRequest(package_path=str(path), options=options)).log


def edited(source, target):
    """ไฟล์รุ่นถัดไปที่แก้เนื้อหาการ์ดหนึ่งใบ เหมือนตอนแก้บทเรียนแล้ว build ใหม่"""
    with zipfile.ZipFile(source) as z:
        assert z.testzip() is None
        z.extractall(target.parent)
    db = sqlite3.connect(target.parent / "collection.anki2")
    nid, flds = db.execute("SELECT id, flds FROM notes ORDER BY id LIMIT 1").fetchone()
    values = flds.split("\x1f")
    values[1] = "แก้แล้ว"
    db.execute("UPDATE notes SET flds = ?, mod = mod + 60 WHERE id = ?", ("\x1f".join(values), nid))
    db.commit()
    db.close()
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
        z.write(target.parent / "collection.anki2", "collection.anki2")
        z.writestr("media", "{}")


with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp)
    col = Collection(str(tmp / "test.anki2"))
    for name, count in expected.items():
        path = DIST / "anki" / f"{name}.apkg"
        log = load(col, path)
        assert len(log.new) == count > 0, f"{name}: นำเข้าได้ {len(log.new)} จาก {count}"
    total = sum(expected.values())
    assert col.card_count() == total

    # ทุกการ์ดต้องแสดงได้ทั้งสองด้าน และไม่มีลิงก์ที่ใช้ได้เฉพาะในเว็บ
    for cid in col.find_cards(""):
        card = col.get_card(cid)
        front, back = card.question(), card.answer()
        text = re.sub(r"<style>.*?</style>|<[^>]+>", "", front, flags=re.S).strip()
        assert text and len(back) > len(front), f"การ์ดว่าง: {front}"
        assert "{{" not in re.sub(r"<code.*?</code>", "", back, flags=re.S), f"template ผิด: {back}"
        assert 'href="/' not in back, f"ลิงก์ไม่เต็ม: {back}"

    # ทบทวนไปแล้วหนึ่งใบ นำเข้ารุ่นใหม่ต้องปรับเนื้อหา ไม่ซ้ำ และประวัติยังอยู่
    for name in expected:
        path = DIST / "anki" / f"{name}.apkg"
        nxt = tmp / name / "next.apkg"
        nxt.parent.mkdir()
        edited(path, nxt)
        nid = next(iter(sqlite3.connect(nxt.parent / "collection.anki2").execute("SELECT id FROM notes ORDER BY id LIMIT 1")))[0]
        cid = col.find_cards(f"nid:{nid}")[0]
        col.sched.set_due_date([cid], "5")
        before = (col.get_card(cid).type, col.get_card(cid).due)
        load(col, nxt)
        assert col.card_count() == total, "นำเข้าซ้ำแล้วได้การ์ดเพิ่ม"
        assert col.get_note(nid).fields[1] == "แก้แล้ว", "เนื้อหาใหม่ไม่เข้า"
        assert (col.get_card(cid).type, col.get_card(cid).due) == before, "ประวัติทบทวนหาย"

    decks = sorted(d.name for d in col.decks.all_names_and_ids() if d.name.count("::") == 2)
    col.close()
    print(f"ผ่าน: Anki นำเข้า {total} การ์ด ({', '.join(f'{k} {v}' for k, v in expected.items())}) ใน {len(decks)} ชุดย่อย")
    print("\n".join(f"  {d}" for d in decks))
