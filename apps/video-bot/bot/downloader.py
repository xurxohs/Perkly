"""Скачивание через yt-dlp (YouTube, Instagram) и свой парсер (Threads)."""
import asyncio
import logging
import shutil
import uuid
from dataclasses import dataclass
from pathlib import Path

import aiohttp
import yt_dlp
from yt_dlp.utils import match_filter_func

from . import media, threads
from .config import Config

log = logging.getLogger(__name__)


class DownloadError(Exception):
    """Ошибка с текстом, который можно показать пользователю."""


@dataclass
class MediaFile:
    path: Path
    kind: str  # video | photo | audio
    width: int = 0
    height: int = 0
    duration: int = 0
    thumb: Path | None = None
    title: str | None = None
    performer: str | None = None


def build_format(limit: int, height: int | None = None, audio_only: bool = False) -> str:
    """Сначала H.264+AAC в MP4 под лимит (без перекодирования), потом всё остальное."""
    if audio_only:
        return "ba[ext=m4a]/ba/b"
    h = f"[height<={height}]" if height else ""
    lv = f"[filesize<?{int(limit * 0.88)}][filesize_approx<?{int(limit * 0.88)}]"
    lb = f"[filesize<?{limit}][filesize_approx<?{limit}]"
    return "/".join(
        [
            f"bv*{h}[vcodec^=avc1]{lv}+ba[ext=m4a]",
            f"b{h}[ext=mp4][vcodec^=avc1]{lb}",
            f"bv*{h}{lv}+ba",
            f"b{h}{lb}",
            # Ничего не влезло: берём минимально подходящее, ниже ужмём ffmpeg.
            f"bv*{h}[vcodec^=avc1]+ba[ext=m4a]",
            f"bv*{h}+ba",
            f"b{h}",
            "b",
        ]
    )


class Downloader:
    def __init__(self, cfg: Config, session: aiohttp.ClientSession):
        self.cfg = cfg
        self.session = session
        cfg.tmp_dir.mkdir(parents=True, exist_ok=True)

    def new_job_dir(self) -> Path:
        d = self.cfg.tmp_dir / uuid.uuid4().hex
        d.mkdir(parents=True)
        return d

    @staticmethod
    def cleanup(job_dir: Path) -> None:
        shutil.rmtree(job_dir, ignore_errors=True)

    # ---------- yt-dlp ----------
    def _ydl_opts(self, job_dir: Path, fmt: str, playlist: bool) -> dict:
        opts = {
            "format": fmt,
            "outtmpl": str(job_dir / "%(id)s_%(autonumber)s.%(ext)s"),
            "merge_output_format": "mp4",
            "noplaylist": not playlist,
            "playlist_items": "1-10",
            "concurrent_fragment_downloads": 8,
            "http_chunk_size": 10 * 1024 * 1024,
            "retries": 3,
            "fragment_retries": 3,
            "socket_timeout": 20,
            "quiet": True,
            "no_warnings": True,
            "noprogress": True,
            "writethumbnail": False,
            "match_filter": match_filter_func(f"!is_live & duration <=? {self.cfg.max_duration_sec}"),
            "postprocessor_args": {"merger": ["-movflags", "+faststart"]},
        }
        if self.cfg.cookies_file:
            opts["cookiefile"] = self.cfg.cookies_file
        if self.cfg.proxy:
            opts["proxy"] = self.cfg.proxy
        return opts

    def _ydl_download(self, url: str, opts: dict) -> list[tuple[Path, dict]]:
        with yt_dlp.YoutubeDL(opts) as ydl:
            info = ydl.extract_info(url, download=True)
        if not info:
            raise DownloadError("Не удалось получить видео")
        entries = [e for e in (info.get("entries") or [info]) if e]
        result = []
        for e in entries:
            for rd in e.get("requested_downloads") or []:
                fp = rd.get("filepath")
                if fp and Path(fp).exists():
                    result.append((Path(fp), e))
        if not result:
            if info.get("is_live"):
                raise DownloadError("Прямые эфиры не скачиваю")
            dur = info.get("duration")
            if dur and dur > self.cfg.max_duration_sec:
                raise DownloadError(f"Видео длиннее {self.cfg.max_duration_sec // 60} минут")
            raise DownloadError("В посте нет видео")
        return result

    async def _via_ytdlp(self, url: str, job_dir: Path, fmt: str, playlist: bool, audio: bool) -> list[MediaFile]:
        opts = self._ydl_opts(job_dir, fmt, playlist)
        try:
            files = await asyncio.to_thread(self._ydl_download, url, opts)
        except yt_dlp.utils.DownloadError as e:
            raise DownloadError(_humanize(str(e))) from e
        out = []
        for path, info in files:
            if audio:
                out.append(
                    MediaFile(path, "audio", duration=int(info.get("duration") or 0),
                              title=info.get("track") or info.get("title"),
                              performer=info.get("artist") or info.get("uploader"))
                )
            else:
                out.append(MediaFile(path, "video", title=info.get("title")))
        return out

    # ---------- Threads ----------
    async def _download_url(self, url: str, dest: Path) -> None:
        headers = {"User-Agent": threads.UA, "Referer": "https://www.threads.com/"}
        async with self.session.get(url, headers=headers, proxy=self.cfg.proxy,
                                    timeout=aiohttp.ClientTimeout(total=300)) as r:
            if r.status != 200:
                raise DownloadError(f"CDN ответил {r.status}")
            size = int(r.headers.get("Content-Length") or 0)
            if size and size > self.cfg.upload_limit * 4:
                raise DownloadError("Файл слишком большой")
            with dest.open("wb") as f:
                async for chunk in r.content.iter_chunked(1 << 16):
                    f.write(chunk)

    async def _via_threads(self, url: str, job_dir: Path) -> list[MediaFile]:
        try:
            items = await threads.extract(url, self.session, self.cfg.proxy)
        except threads.ThreadsError as e:
            raise DownloadError(str(e)) from e
        items = items[:10]
        files = []
        for i, it in enumerate(items):
            ext = "mp4" if it["type"] == "video" else "jpg"
            files.append(MediaFile(job_dir / f"threads_{i}.{ext}", it["type"]))
        await asyncio.gather(*(self._download_url(it["url"], f.path) for it, f in zip(items, files)))
        return files

    # ---------- общий вход ----------
    async def fetch(self, url: str, platform: str, height: int | None = None, audio: bool = False) -> tuple[Path, list[MediaFile]]:
        job_dir = self.new_job_dir()
        try:
            if platform == "threads":
                files = await self._via_threads(url, job_dir)
            else:
                fmt = build_format(self.cfg.upload_limit, height, audio)
                files = await self._via_ytdlp(url, job_dir, fmt, playlist=platform == "instagram", audio=audio)
            for f in files:
                await self._finalize(f)
            return job_dir, files
        except BaseException:
            self.cleanup(job_dir)
            raise

    async def _finalize(self, f: MediaFile) -> None:
        limit = self.cfg.upload_limit
        if f.kind == "audio":
            if f.path.stat().st_size > limit:
                raise DownloadError("Аудио больше лимита Telegram")
            return
        if f.kind == "photo":
            return
        p = await media.probe(f.path)
        if f.path.stat().st_size <= limit:
            f.path = await media.make_telegram_friendly(f.path, p)
        if f.path.stat().st_size > limit:
            # Сжатие сразу выдаёт H.264 MP4, так что отдельная перепаковка не нужна.
            try:
                f.path = await media.compress_to_limit(f.path, p, limit)
            except media.TooLong as e:
                raise DownloadError(str(e)) from e
            p = await media.probe(f.path)
        f.width, f.height, f.duration = p.width, p.height, int(round(p.duration))
        f.thumb = await media.thumbnail(f.path, p.duration)


def _humanize(err: str) -> str:
    low = err.lower()
    if "login" in low or "cookies" in low or "rate-limit" in low or "sign in" in low:
        return "Площадка просит авторизацию. Нужен файл cookies (см. COOKIES_FILE в README)"
    if "private" in low:
        return "Это приватный пост или видео"
    if "unavailable" in low or "not available" in low or "removed" in low:
        return "Видео недоступно или удалено"
    if "unsupported url" in low:
        return "Такую ссылку не поддерживаю"
    return "Не получилось скачать. Попробуйте ещё раз позже"
