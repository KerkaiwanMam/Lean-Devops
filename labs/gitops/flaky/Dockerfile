# เวอร์ชันที่ "ดูปกติ" แต่ตอบ 500 บางส่วน ใช้ฝึก canary (ตอน 9.8)
FROM demo:2
COPY flaky.py .
ENV APP_VERSION=3-flaky FAIL_RATE=0.3
CMD ["/venv/bin/gunicorn", "--bind", "0.0.0.0:8080", "--threads", "4", "--worker-tmp-dir", "/dev/shm", "--no-control-socket", "flaky:create_app()"]
