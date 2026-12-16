import os
from dataclasses import dataclass, field
from pathlib import Path


def _int(name: str, default: int) -> int:
    v = os.getenv(name)
    return int(v) if v else default


def _existing_file(path: str | None) -> str | None:
    """Пустой или отсутствующий cookies.txt просто игнорируем."""
    return path if path and os.path.isfile(path) and os.path.getsize(path) > 0 else None


@dataclass(frozen=True)
class Config:
    token: str = field(default_factory=lambda: os.environ["BOT_TOKEN"])
    # Свой сервер Bot API (telegram-bot-api): лимит отправки 2 ГБ вместо 50 МБ.
    local_api_url: str | None = field(default_factory=lambda: os.getenv("LOCAL_API_URL") or None)
    max_parallel: int = field(default_factory=lambda: _int("MAX_PARALLEL", 3))
    max_per_user: int = field(default_factory=lambda: _int("MAX_PER_USER", 1))
    max_duration_sec: int = field(default_factory=lambda: _int("MAX_DURATION_SEC", 3 * 60 * 60))
    data_dir: Path = field(default_factory=lambda: Path(os.getenv("DATA_DIR", "./data")))
    cookies_file: str | None = field(default_factory=lambda: _existing_file(os.getenv("COOKIES_FILE")))
    proxy: str | None = field(default_factory=lambda: os.getenv("YTDLP_PROXY") or None)

    @property
    def upload_limit(self) -> int:
        # Оставляем запас ~5% под multipart-заголовки.
        mb = 2000 if self.local_api_url else 50
        return int(mb * 1024 * 1024 * 0.95)

    @property
    def tmp_dir(self) -> Path:
        return self.data_dir / "tmp"

    @property
    def db_path(self) -> Path:
        return self.data_dir / "cache.sqlite3"
