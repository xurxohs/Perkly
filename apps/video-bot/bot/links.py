"""Распознавание ссылок и нормализация для ключа кэша."""
import re
from urllib.parse import parse_qs, urlparse, urlunparse

URL_RE = re.compile(r"https?://[^\s<>\"']+", re.I)

_YT_ID = re.compile(r"^[A-Za-z0-9_-]{11}$")


def find_urls(text: str) -> list[str]:
    return [u.rstrip(").,!?»") for u in URL_RE.findall(text or "")]


def platform_of(url: str) -> str | None:
    host = (urlparse(url).hostname or "").lower().removeprefix("www.").removeprefix("m.")
    if host in {"youtube.com", "youtu.be", "music.youtube.com", "youtube-nocookie.com"}:
        return "youtube"
    if host in {"instagram.com", "instagr.am", "ddinstagram.com"}:
        return "instagram"
    if host in {"threads.net", "threads.com"}:
        return "threads"
    return None


def youtube_id(url: str) -> str | None:
    p = urlparse(url)
    host = (p.hostname or "").lower()
    if host.endswith("youtu.be"):
        cand = p.path.strip("/").split("/")[0]
    else:
        q = parse_qs(p.query)
        if "v" in q:
            cand = q["v"][0]
        else:
            parts = [x for x in p.path.split("/") if x]
            # /shorts/ID, /live/ID, /embed/ID
            cand = parts[1] if len(parts) >= 2 and parts[0] in {"shorts", "live", "embed", "v"} else ""
    return cand if _YT_ID.match(cand or "") else None


def cache_key(url: str, platform: str, variant: str = "auto") -> str:
    """Один и тот же ролик с разными трекинг-параметрами (?si=, ?igsh=) даёт один ключ."""
    if platform == "youtube" and (vid := youtube_id(url)):
        return f"yt:{vid}:{variant}"
    p = urlparse(url)
    path = re.sub(r"/+$", "", p.path)
    host = (p.hostname or "").lower().removeprefix("www.").removeprefix("m.")
    if platform == "threads":
        host = "threads"
    if platform == "instagram":
        # /username/reel/CODE -> /reel/CODE
        m = re.search(r"/(p|reel|reels|tv|stories/[^/]+)/([^/?#]+)", path)
        if m:
            kind = "reel" if m.group(1) in {"reels", "tv"} else m.group(1)
            path = f"/{kind}/{m.group(2)}"
    return f"{platform}:{host}{path}:{variant}"


def clean_url(url: str) -> str:
    p = urlparse(url)
    if platform_of(url) == "youtube":
        vid = youtube_id(url)
        return f"https://www.youtube.com/watch?v={vid}" if vid else url
    return urlunparse(p._replace(query="", fragment=""))
