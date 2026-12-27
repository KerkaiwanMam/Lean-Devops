"""แอปย่อ URL ขนาดเล็ก ใช้ฝึก Docker และ CI/CD"""

import logging
import os
import secrets
from urllib.parse import urlsplit

import redis
from flask import Flask, jsonify, redirect, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, generate_latest

REQUESTS = Counter("http_requests_total", "จำนวน HTTP request", ["path", "code"])


class MemoryStore:
    """เก็บใน memory: ข้อมูลหายเมื่อปิดแอป ใช้ตอนทดสอบ"""

    def __init__(self):
        self._data = {}

    def set(self, key, value):
        self._data[key] = value

    def get(self, key):
        return self._data.get(key)


def make_store():
    url = os.environ.get("REDIS_URL")
    return redis.Redis.from_url(url, decode_responses=True) if url else MemoryStore()


def create_app(store=None):
    app = Flask(__name__)
    logging.basicConfig(level=logging.INFO)  # log ออก stderr ให้ docker logs เก็บ
    store = store if store is not None else make_store()

    @app.after_request
    def count(response):
        # ใช้รูปแบบ route ไม่ใช่ URL จริง เพื่อไม่ให้จำนวน metric โตไม่จำกัด
        path = request.url_rule.rule if request.url_rule else "unmatched"
        REQUESTS.labels(path, response.status_code).inc()
        return response

    @app.get("/healthz")
    def healthz():
        return jsonify(status="ok")

    @app.get("/version")
    def version():
        return jsonify(version=os.environ.get("APP_VERSION", "dev"))

    @app.get("/metrics")
    def metrics():
        return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}

    @app.post("/links")
    def create_link():
        body = request.get_json(silent=True)
        url = body.get("url") if isinstance(body, dict) else None
        if not isinstance(url, str) or not is_web_url(url):
            return jsonify(error="ต้องส่ง url ที่ขึ้นต้นด้วย http:// หรือ https://"), 400
        link_id = secrets.token_urlsafe(6)
        store.set(link_id, url)
        return jsonify(id=link_id), 201

    @app.get("/links/<link_id>")
    def open_link(link_id):
        url = store.get(link_id)
        return redirect(url) if url else (jsonify(error="ไม่พบลิงก์"), 404)

    return app


def is_web_url(url):
    try:
        parts = urlsplit(url)
    except ValueError:
        return False
    return parts.scheme in ("http", "https") and bool(parts.netloc)


if __name__ == "__main__":
    create_app().run(host="0.0.0.0", port=int(os.environ.get("PORT", "8080")))
