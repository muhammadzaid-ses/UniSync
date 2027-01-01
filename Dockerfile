FROM debian:bookworm-slim AS client
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl git xz-utils unzip zip libglu1-mesa && rm -rf /var/lib/apt/lists/*
RUN curl -fSL --retry 3 https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.50.4-stable.tar.xz -o /tmp/flutter.tar.xz && \
    echo '42e2c5ae1fb14b1653570b17d5f7b30d11cc3fb412d03e695ef8150bb8abf468  /tmp/flutter.tar.xz' | sha256sum -c - && \
    tar -C /opt -xf /tmp/flutter.tar.xz && rm /tmp/flutter.tar.xz && git config --global --add safe.directory /opt/flutter
ENV PATH="/opt/flutter/bin:${PATH}" CI=true
WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter config --no-analytics && flutter pub get --enforce-lockfile
COPY assets/ assets/
COPY web/ web/
COPY lib/ lib/
ARG UNISYNC_SHEET_ID=1vlTuotLw34fedME3gNQj09cZw-todVomxAiu5P1wZ6Q
RUN flutter build web --release --no-pub --no-web-resources-cdn \
    --dart-define=UNISYNC_API=/api --dart-define=UNISYNC_SHEET_ID=${UNISYNC_SHEET_ID}

FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 UNISYNC_DATABASE=/data/unisync.sqlite3
RUN apt-get update && apt-get install -y --no-install-recommends \
    tesseract-ocr tesseract-ocr-eng && rm -rf /var/lib/apt/lists/* && mkdir -p /data
WORKDIR /app
COPY server/requirements.txt server/
RUN pip install --no-cache-dir -r server/requirements.txt
COPY server/ server/
COPY --from=client /app/build/web/ build/web/
EXPOSE 8000
CMD ["sh", "-c", "exec python -m uvicorn server.app:app --host 0.0.0.0 --port ${PORT:-8000}"]
