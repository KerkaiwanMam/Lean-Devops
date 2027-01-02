"""ทำให้แอปบอกอาการได้สามทาง: metric, log และ trace ใช้ร่วมกันทั้งสอง service"""

import json
import logging
import os
import sys
import time

import faults
from flask import g, request
from opentelemetry import trace
from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
from opentelemetry.instrumentation.flask import FlaskInstrumentor
from opentelemetry.instrumentation.redis import RedisInstrumentor
from opentelemetry.instrumentation.requests import RequestsInstrumentor
from opentelemetry.sdk.resources import Resource
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor
from prometheus_client import REGISTRY, Counter, Gauge, Histogram
from prometheus_client.openmetrics.exposition import CONTENT_TYPE_LATEST, generate_latest

SERVICE = os.environ["SERVICE"]
VERSION = os.environ.get("APP_VERSION", "1")
QUIET = ("/healthz", "/metrics")  # ระบบเรียกเอง ไม่ใช่ผู้ใช้

REQUESTS = Counter("http_requests_total", "จำนวน request", ["path", "code"])
DURATION = Histogram(
    "http_request_duration_seconds",
    "เวลาที่ใช้ตอบ",
    ["path"],
    buckets=[0.005, 0.01, 0.025, 0.05, 0.1, 0.2, 0.3, 0.5, 1, 2.5, 5],
)
for bad in (500, 502, 503):  # เริ่มที่ 0 ไม่อย่างนั้น error ครั้งแรกจะไม่ถูกนับ (ตอน 10.3)
    REQUESTS.labels("/links", bad)
IN_PROGRESS = Gauge("http_requests_in_progress", "request ที่กำลังทำอยู่")
Gauge("app_info", "เวอร์ชันที่รันอยู่", ["version"]).labels(VERSION).set(1)


class JsonFormatter(logging.Formatter):
    """หนึ่งเหตุการณ์ = หนึ่งบรรทัด JSON ค้นด้วยชื่อช่องได้"""

    def format(self, record):
        line = {
            "time": self.formatTime(record, "%Y-%m-%dT%H:%M:%S%z"),
            "level": record.levelname.lower(),
            "msg": record.getMessage(),
            **getattr(record, "fields", {}),
        }
        context = trace.get_current_span().get_span_context()
        if context.is_valid:
            line["trace_id"] = format(context.trace_id, "032x")
        if record.exc_info:
            line["error"] = self.formatException(record.exc_info).splitlines()[-1]
        return json.dumps(line, ensure_ascii=False)


def log(level, msg, **fields):
    logging.getLogger("app").log(level, msg, extra={"fields": fields})


def setup(app):
    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(JsonFormatter())
    logging.basicConfig(level=logging.INFO, handlers=[handler])
    logging.getLogger("urllib3").setLevel(logging.ERROR)

    resource = Resource.create({"service.name": SERVICE, "service.version": VERSION})
    provider = TracerProvider(resource=resource)
    provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter(), schedule_delay_millis=1000))
    trace.set_tracer_provider(provider)
    FlaskInstrumentor().instrument_app(app, excluded_urls="healthz,metrics")
    RequestsInstrumentor().instrument()
    RedisInstrumentor().instrument()

    @app.before_request
    def start():
        g.start = time.perf_counter()
        if request.path not in QUIET:
            IN_PROGRESS.inc()
            g.counted = True

    @app.after_request
    def finish(response):
        if request.path in QUIET:
            return response
        seconds = time.perf_counter() - g.start
        # ใช้รูปแบบ route ไม่ใช่ URL จริง ไม่อย่างนั้นลิงก์ละหนึ่งเส้น (ตอน 10.2)
        path = request.url_rule.rule if request.url_rule else "unmatched"
        path = faults.label(path, request.path)
        REQUESTS.labels(path, response.status_code).inc()
        # แนบ trace_id ไปกับตัวเลข กดจากกราฟไปหา trace ได้ (ตอน 10.6)
        context = trace.get_current_span().get_span_context()
        DURATION.labels(path).observe(seconds, {"trace_id": format(context.trace_id, "032x")})
        log(
            logging.ERROR if response.status_code >= 500 else logging.INFO,
            "request",
            method=request.method,
            path=path,
            code=response.status_code,
            ms=round(seconds * 1000, 1),
            client=request.headers.get("User-Agent", "-"),
        )
        return response

    @app.teardown_request
    def done(_error):
        if g.pop("counted", False):
            IN_PROGRESS.dec()

    @app.get("/healthz")
    def healthz():
        return {"status": "ok"}

    @app.get("/metrics")
    def metrics():
        return generate_latest(REGISTRY), 200, {"Content-Type": CONTENT_TYPE_LATEST}
