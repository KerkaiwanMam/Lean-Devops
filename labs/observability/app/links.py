"""แอปย่อลิงก์ตัวเดิม แต่ก่อนรับลิงก์ใหม่ต้องถาม checker ก่อนว่าปลอดภัยไหม"""

import logging
import os
import secrets
from urllib.parse import urlsplit

import faults
import redis
import requests
from flask import Flask, jsonify, redirect, request
from opentelemetry import trace
from telemetry import log, setup

CHECKER = os.environ.get("CHECKER_URL", "http://checker:8080")


def create_app():
    app = Flask(__name__)
    setup(app)
    store = redis.Redis(host="redis", decode_responses=True, socket_timeout=1, socket_connect_timeout=1, retry=None)
    faults.install(app)

    @app.post("/links")
    def create_link():
        body = request.get_json(silent=True)
        url = body.get("url") if isinstance(body, dict) else None
        if not isinstance(url, str) or not url.startswith(("http://", "https://")):
            return jsonify(error="ต้องส่ง url ที่ขึ้นต้นด้วย http:// หรือ https://"), 400
        host = urlsplit(url).netloc
        trace.get_current_span().set_attribute("link.host", host)
        try:
            answer = requests.get(f"{CHECKER}/check", params={"url": url}, timeout=2)
            answer.raise_for_status()
        except requests.RequestException as error:
            log(logging.ERROR, "ถาม checker ไม่สำเร็จ", host=host, reason=type(error).__name__)
            return jsonify(error="ตรวจลิงก์ไม่ได้"), 502
        if not answer.json()["safe"]:
            return jsonify(error="ลิงก์นี้ไม่ปลอดภัย"), 422
        link_id = secrets.token_urlsafe(6)
        store.set(f"link:{link_id}", url, ex=3600)
        store.lpush("recent", link_id)
        store.ltrim("recent", 0, 49)
        return jsonify(id=link_id), 201

    @app.get("/links/<link_id>")
    def open_link(link_id):
        url = store.get(f"link:{link_id}")
        return redirect(url) if url else (jsonify(error="ไม่พบลิงก์"), 404)

    @app.get("/recent")
    def recent():
        ids = store.lrange("recent", 0, 49)
        if faults.active("f5"):
            urls = faults.f5(store, ids)
        else:
            urls = store.mget([f"link:{i}" for i in ids]) if ids else []
        return jsonify([{"id": i, "url": u} for i, u in zip(ids, urls)])

    @app.errorhandler(redis.RedisError)
    def redis_failed(error):
        trace.get_current_span().record_exception(error)
        log(logging.ERROR, "ใช้ Redis ไม่ได้", reason=f"{type(error).__name__}: {error}")
        return faults.f10() if faults.active("f10") else (jsonify(error="ระบบขัดข้อง"), 503)

    return app
