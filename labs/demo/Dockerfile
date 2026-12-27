# ---- stage 1: ติดตั้ง dependency ----
FROM python:3.13-slim AS build
WORKDIR /app
RUN python -m venv /venv
COPY requirements.txt .
RUN /venv/bin/pip install --no-cache-dir -r requirements.txt

# ---- stage 2: image ที่ใช้จริง ----
FROM python:3.13-slim
WORKDIR /app
COPY --from=build /venv /venv
COPY app.py .
ARG APP_VERSION=dev
ENV APP_VERSION=$APP_VERSION PYTHONUNBUFFERED=1
USER 10001
EXPOSE 8080
HEALTHCHECK --interval=5s --timeout=3s --start-period=10s --retries=3 \
  CMD ["/venv/bin/python", "-c", "import urllib.request as u; u.urlopen('http://127.0.0.1:8080/healthz', timeout=2)"]
CMD ["/venv/bin/gunicorn", "--bind", "0.0.0.0:8080", "--threads", "4", "--worker-tmp-dir", "/dev/shm", "--no-control-socket", "app:create_app()"]
