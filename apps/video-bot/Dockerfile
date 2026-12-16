FROM python:3.13-slim

RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg ca-certificates \
    && rm -rf /var/lib/apt/lists/*
# YouTube в yt-dlp требует JS-рантайм (Deno) для расшифровки подписей.
COPY --from=denoland/deno:bin /deno /usr/local/bin/deno

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY bot ./bot
COPY entrypoint.sh .

ENV PYTHONUNBUFFERED=1 DATA_DIR=/data
VOLUME /data
ENTRYPOINT ["sh", "/app/entrypoint.sh"]
