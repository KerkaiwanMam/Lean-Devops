"""แอป demo ที่สุ่มตอบ 500 แต่ /healthz ยังปกติ Kubernetes จึงมองไม่เห็นปัญหา"""

import os
import random

import app as demo
from flask import abort, request


def create_app():
    app = demo.create_app()
    rate = float(os.environ.get("FAIL_RATE", "0.3"))

    @app.before_request
    def sometimes_fail():
        if request.path not in ("/healthz", "/metrics") and random.random() < rate:
            abort(500)

    return app
