"""ผู้ใช้จำลอง ส่ง request ตามจังหวะคงที่ ไม่รอให้ตัวก่อนหน้าเสร็จ และนับผลจากฝั่งผู้ใช้เอง"""

import json
import os
import random
import threading
import time
from concurrent.futures import ThreadPoolExecutor

import requests
from prometheus_client import Counter, Histogram, start_http_server

BASE = os.environ.get("TARGET", "http://links:8080")
RPS = float(os.environ.get("RPS", "20"))
EXTRA = float(os.environ.get("EXTRA_RPS", "0"))
HOSTS = ["news.example", "shop.example", "blog.example", "video.example"]

RESULTS = Counter("user_requests_total", "ผลที่ผู้ใช้ได้รับ", ["result"])
WAIT = Histogram("user_wait_seconds", "เวลาที่ผู้ใช้รอ", buckets=[0.05, 0.1, 0.3, 0.5, 1, 2, 3])
known = []
local = threading.local()


def call(method, path, agent, **kwargs):
    if not hasattr(local, "session"):
        local.session = requests.Session()
    return local.session.request(
        method, BASE + path, timeout=3, allow_redirects=False, headers={"User-Agent": agent}, **kwargs
    )


def once(agent):
    start = time.perf_counter()
    try:
        dice = random.random()
        if dice < 0.2 or not known:
            url = f"https://{random.choice(HOSTS)}/{random.randrange(10**6)}"
            answer = call("POST", "/links", agent, json={"url": url})
            ok = answer.status_code == 201
            if ok:
                known.append(answer.json()["id"])
                del known[:-200]
        elif dice < 0.3:
            answer = call("GET", "/recent", agent)
            ok = answer.status_code == 200 and isinstance(answer.json(), list)
        else:
            answer = call("GET", f"/links/{random.choice(known)}", agent)
            ok = answer.status_code == 302
        result = "ok" if ok else "bad"
    except (requests.RequestException, KeyError, json.JSONDecodeError):
        result = "bad"
    RESULTS.labels(result).inc()
    WAIT.observe(time.perf_counter() - start)


def drive(pool, rps, agent):
    next_at = time.monotonic()
    while True:
        next_at += random.expovariate(rps)
        time.sleep(max(0, next_at - time.monotonic()))
        pool.submit(once, agent)


if __name__ == "__main__":
    for name in ("ok", "bad"):
        RESULTS.labels(name)
    start_http_server(9100)
    workers = ThreadPoolExecutor(200)
    if EXTRA:
        threading.Thread(target=drive, args=(workers, EXTRA, "price-bot/0.3"), daemon=True).start()
    drive(workers, RPS, "web/1.0")
