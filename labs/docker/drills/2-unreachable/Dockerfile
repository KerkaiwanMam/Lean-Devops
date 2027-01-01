FROM python:3.13-slim
WORKDIR /srv
RUN echo "hello" > index.html
CMD ["python", "-m", "http.server", "8000", "--bind", "127.0.0.1"]
