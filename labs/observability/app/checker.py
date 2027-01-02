"""ตรวจว่าลิงก์ปลอดภัยไหม ของจริงจะถามฐานข้อมูลเว็บอันตราย ที่นี่รอสั้น ๆ แทน"""

import random
import time
from urllib.parse import urlsplit

import faults
from flask import Flask, jsonify, request
from opentelemetry import trace
from telemetry import setup

tracer = trace.get_tracer("checker")


def create_app():
    app = Flask(__name__)
    setup(app)

    @app.get("/check")
    def check():
        host = urlsplit(request.args.get("url", "")).netloc
        # span ที่เขียนเอง ให้เห็นว่าเวลาหมดไปกับอะไร
        with tracer.start_as_current_span("lookup blocklist", attributes={"link.host": host}):
            time.sleep(random.uniform(0.005, 0.02))
            faults.lookup(host)
        return jsonify(safe=not host.endswith(".bad.example"))

    return app
