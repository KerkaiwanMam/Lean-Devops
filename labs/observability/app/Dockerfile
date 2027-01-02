FROM python:3.13-slim AS build
RUN python -m venv /venv
COPY requirements.txt .
RUN /venv/bin/pip install --no-cache-dir -r requirements.txt

FROM python:3.13-slim
WORKDIR /app
COPY --from=build /venv /venv
COPY *.py .
ENV PYTHONUNBUFFERED=1 PATH=/venv/bin:$PATH
USER 10001
EXPOSE 8080
# 8 thread = ทำพร้อมกันได้ 8 request ตัวเลขนี้คือเพดานที่ใช้ดู saturation (หนึ่งตัวใช้ตอบ /metrics)
CMD ["sh", "-c", "exec gunicorn --bind 0.0.0.0:8080 --threads 8 --worker-tmp-dir /dev/shm --no-control-socket \"$SERVICE:create_app()\""]
