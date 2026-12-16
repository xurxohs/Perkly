"""ffprobe/ffmpeg: метаданные, превью, перепаковка и сжатие под лимит Telegram."""
import asyncio
import json
import logging
from dataclasses import dataclass
from pathlib import Path

log = logging.getLogger(__name__)

# Кодеки, которые Telegram проигрывает во встроенном плеере на всех платформах.
_PLAYABLE_V = {"h264", "hevc"}


@dataclass
class Probe:
    width: int = 0
    height: int = 0
    duration: float = 0.0
    vcodec: str | None = None
    acodec: str | None = None
    fmt: str = ""


async def _run(*args: str) -> tuple[int, bytes, bytes]:
    proc = await asyncio.create_subprocess_exec(
        *args, stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE
    )
    out, err = await proc.communicate()
    return proc.returncode, out, err


async def probe(path: Path) -> Probe:
    code, out, _ = await _run(
        "ffprobe", "-v", "error", "-print_format", "json", "-show_streams", "-show_format", str(path)
    )
    if code != 0:
        return Probe()
    data = json.loads(out or b"{}")
    p = Probe(fmt=data.get("format", {}).get("format_name", ""))
    try:
        p.duration = float(data.get("format", {}).get("duration") or 0)
    except ValueError:
        pass
    for s in data.get("streams", []):
        if s.get("codec_type") == "video" and not p.vcodec and s.get("disposition", {}).get("attached_pic") != 1:
            p.vcodec, p.width, p.height = s.get("codec_name"), s.get("width") or 0, s.get("height") or 0
            rot = (s.get("tags") or {}).get("rotate") or next(
                (d.get("rotation") for d in s.get("side_data_list", []) if "rotation" in d), 0
            )
            if abs(int(float(rot or 0))) in (90, 270):
                p.width, p.height = p.height, p.width
        elif s.get("codec_type") == "audio" and not p.acodec:
            p.acodec = s.get("codec_name")
    return p


async def thumbnail(video: Path, duration: float) -> Path | None:
    """JPEG 320px ≤200 КБ — требование Telegram к thumbnail."""
    out = video.with_suffix(".thumb.jpg")
    ss = "1" if duration > 2 else "0"
    code, _, _ = await _run(
        "ffmpeg", "-y", "-v", "error", "-ss", ss, "-i", str(video), "-frames:v", "1",
        "-vf", "scale=320:320:force_original_aspect_ratio=decrease", "-q:v", "5", str(out),
    )
    return out if code == 0 and out.exists() and out.stat().st_size < 200_000 else None


async def make_telegram_friendly(path: Path, p: Probe) -> Path:
    """Видео в MP4 с H.264/HEVC + faststart, чтобы оно стримилось в Telegram сразу."""
    if p.vcodec in _PLAYABLE_V and "mp4" in p.fmt and p.acodec in (None, "aac", "mp3"):
        return path
    out = path.with_name(path.stem + ".tg.mp4")
    if p.vcodec in _PLAYABLE_V:
        v_args = ["-c:v", "copy"]
    else:
        v_args = ["-c:v", "libx264", "-preset", "veryfast", "-crf", "23", "-pix_fmt", "yuv420p"]
    a_args = ["-c:a", "copy"] if p.acodec in ("aac", "mp3") else ["-c:a", "aac", "-b:a", "128k"]
    code, _, err = await _run(
        "ffmpeg", "-y", "-v", "error", "-i", str(path), "-map", "0:v:0", "-map", "0:a:0?",
        *v_args, *a_args, "-movflags", "+faststart", str(out),
    )
    if code != 0:
        log.warning("remux failed: %s", err[-500:])
        return path
    path.unlink(missing_ok=True)
    return out


class TooLong(Exception):
    pass


async def compress_to_limit(path: Path, p: Probe, limit: int) -> Path:
    """Однопроходное ABR-сжатие под лимит размера; при перелёте второй заход с запасом."""
    if p.duration <= 0:
        raise TooLong("Не удалось определить длительность для сжатия")
    audio_k = 96 if p.acodec else 0
    factor = 0.92
    for _ in range(2):
        total_k = limit * 8 * factor / p.duration / 1000
        v_k = int(total_k - audio_k)
        if v_k < 120:
            raise TooLong("Видео слишком длинное, чтобы ужать его под лимит Telegram")
        h = 1080 if v_k >= 2500 else 720 if v_k >= 1200 else 480 if v_k >= 550 else 360
        h = min(h, p.height or h)
        out = path.with_name(path.stem + f".c{h}.mp4")
        code, _, err = await _run(
            "ffmpeg", "-y", "-v", "error", "-i", str(path), "-map", "0:v:0", "-map", "0:a:0?",
            "-vf", f"scale=-2:'min({h},ih)'", "-c:v", "libx264", "-preset", "veryfast",
            "-b:v", f"{v_k}k", "-maxrate", f"{int(v_k * 1.4)}k", "-bufsize", f"{v_k * 2}k",
            "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", f"{audio_k or 96}k",
            "-movflags", "+faststart", str(out),
        )
        if code != 0:
            raise RuntimeError(f"ffmpeg: {err[-300:].decode(errors='ignore')}")
        if out.stat().st_size <= limit:
            path.unlink(missing_ok=True)
            return out
        out.unlink(missing_ok=True)
        factor *= 0.85
    raise TooLong("Не получилось ужать видео под лимит")
