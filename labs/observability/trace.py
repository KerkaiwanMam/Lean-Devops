"""วาด trace จาก JSON ของ Tempo เป็นแผนภาพใน terminal"""

import json
import signal
import sys

signal.signal(signal.SIGPIPE, signal.SIG_DFL)  # ใช้กับ | head ได้

spans = []
for batch in json.load(sys.stdin).get("trace", {}).get("resourceSpans", []):
    names = {a["key"]: a["value"] for a in batch["resource"]["attributes"]}
    for scope in batch["scopeSpans"]:
        for span in scope["spans"]:
            spans.append({**span, "service": names["service.name"]["stringValue"]})
if not spans:
    sys.exit("ไม่พบ trace นี้ (อาจยังมาไม่ถึง ลองใหม่ในอีกสักครู่)")

ids = {s["spanId"] for s in spans}
begin = min(int(s["startTimeUnixNano"]) for s in spans)
total = max(int(s["endTimeUnixNano"]) for s in spans) - begin or 1
WIDTH = 30


def show(span, depth):
    start, end = int(span["startTimeUnixNano"]) - begin, int(span["endTimeUnixNano"]) - begin
    left = min(WIDTH - 1, start * WIDTH // total)
    bar = " " * left + "█" * max(1, (end - start) * WIDTH // total)
    mark = " ✗" if span.get("status", {}).get("code") in (2, "STATUS_CODE_ERROR") else ""
    print(f"{'  ' * depth + span['name']:<30.30} {span['service']:<8} {(end - start) / 1e6:>7.1f}ms |{bar:<{WIDTH}}|{mark}")
    for event in span.get("events", []):
        info = {a["key"]: a["value"].get("stringValue") for a in event.get("attributes", [])}
        if "exception.type" in info:
            print(f"{'  ' * depth}  ! {info['exception.type']}: {info.get('exception.message')}")
    for child in sorted(spans, key=lambda s: int(s["startTimeUnixNano"])):
        if child.get("parentSpanId") == span["spanId"]:
            show(child, depth + 1)


for root in spans:
    if root.get("parentSpanId") not in ids:
        show(root, 0)
