"""มือถือของเวรประจำสัปดาห์ รับข้อความจาก Alertmanager แล้วพิมพ์ออกมา"""

from datetime import datetime

from flask import Flask, request

app = Flask(__name__)
inbox = []


@app.post("/<channel>")
def receive(channel):
    now = datetime.now().strftime("%H:%M:%S")
    for alert in request.get_json()["alerts"]:
        name, text = alert["labels"]["alertname"], alert["annotations"].get("summary", "")
        line = f"{now} [{channel}] {alert['status'].upper():8} {name}: {text}"
        inbox.append(line)
        print(line, flush=True)
    return "", 204


@app.get("/")
def show():
    return "\n".join(inbox[-50:]) + "\n", 200, {"Content-Type": "text/plain; charset=utf-8"}


@app.delete("/")
def clear():
    inbox.clear()
    return "", 204
