"""โจทย์ไล่ปัญหาของตอน 10.11  เปิดด้วย fault.sh เท่านั้น

อ่านไฟล์นี้ก่อนทำโจทย์ = เห็นเฉลย
"""

import os
import random
import threading
import time

from flask import jsonify, request

FAULT = os.environ.get("FAULT", "")
_lock = threading.Lock()
_leak = []


def active(name):
    return FAULT == name


def label(route, path):
    """แบบฝึกตอน 10.2: ใช้ URL จริงเป็น label แทนรูปแบบ route"""
    return path if active("rawpath") else route


def lookup(host):
    if active("f1") and random.random() < 0.3:
        time.sleep(1.2)
    if active("f2") and host == "shop.example":
        raise ValueError(f"อ่านรายการของ {host} ไม่ได้")


def f5(store, ids):
    urls = []
    for i in ids:
        urls.append(store.get(f"link:{i}"))
        time.sleep(0.01)  # ระยะทางไปกลับของ network จริง
    return urls


def f10():
    return jsonify(error="ระบบขัดข้อง"), 200


def install(app):
    @app.before_request
    def maybe_break():
        if active("f9") and request.path == "/metrics":
            return "", 500
        if request.path in ("/healthz", "/metrics"):
            return None
        if active("f6"):
            _leak.append(b"x" * 200_000)
        if active("f7"):
            with _lock:
                time.sleep(0.06)
        return None
