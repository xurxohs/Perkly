#!/bin/sh
# Площадки часто ломают yt-dlp; свежая версия при каждом старте чинит большинство проблем.
if [ "${YTDLP_AUTOUPDATE:-1}" = "1" ]; then
  pip install -q --no-cache-dir -U "yt-dlp[default]" || echo "yt-dlp update failed, using bundled version"
fi
rm -rf "${DATA_DIR:-/data}/tmp"
exec python -m bot
