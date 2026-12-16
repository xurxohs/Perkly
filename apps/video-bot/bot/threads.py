"""Threads: в yt-dlp нет экстрактора, поэтому достаём прямые ссылки из JSON страницы."""
import html
import json
import re
from urllib.parse import urlparse

import aiohttp

UA = (
    "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 "
    "(KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"
)
_SCRIPT_RE = re.compile(r'<script[^>]+type="application/json"[^>]*>(.*?)</script>', re.S)
_OG_VIDEO_RE = re.compile(r'<meta[^>]+property="og:video(?::secure_url)?"[^>]+content="([^"]+)"', re.I)


class ThreadsError(Exception):
    pass


def post_code(url: str) -> str | None:
    m = re.search(r"/post/([A-Za-z0-9_-]+)", urlparse(url).path)
    return m.group(1) if m else None


def _walk(node):
    if isinstance(node, dict):
        yield node
        for v in node.values():
            yield from _walk(v)
    elif isinstance(node, list):
        for v in node:
            yield from _walk(v)


def _best_video(media: dict) -> str | None:
    versions = media.get("video_versions") or []
    return versions[0].get("url") if versions else None


def _best_image(media: dict) -> str | None:
    cands = (media.get("image_versions2") or {}).get("candidates") or []
    if not cands:
        return None
    return max(cands, key=lambda c: (c.get("width") or 0) * (c.get("height") or 0)).get("url")


def _media_items(post: dict) -> list[dict]:
    """[{type: video|photo, url}] для поста, с учётом каруселей."""
    nodes = post.get("carousel_media") or [post]
    items = []
    for m in nodes:
        if v := _best_video(m):
            items.append({"type": "video", "url": v})
        elif i := _best_image(m):
            items.append({"type": "photo", "url": i})
    return items


def parse_page(page: str, code: str | None) -> list[dict]:
    fallback: list[dict] = []
    for raw in _SCRIPT_RE.findall(page):
        if "video_versions" not in raw and "image_versions2" not in raw:
            continue
        try:
            data = json.loads(raw)
        except ValueError:
            continue
        for node in _walk(data):
            if not isinstance(node, dict) or not ("video_versions" in node or "carousel_media" in node):
                continue
            items = _media_items(node)
            if not items:
                continue
            if code and node.get("code") == code:
                return items
            if not fallback:
                fallback = items
    if fallback:
        return fallback
    if m := _OG_VIDEO_RE.search(page):
        return [{"type": "video", "url": html.unescape(m.group(1))}]
    return []


async def extract(url: str, session: aiohttp.ClientSession, proxy: str | None = None) -> list[dict]:
    headers = {"User-Agent": UA, "Accept-Language": "en-US,en;q=0.9", "Sec-Fetch-Mode": "navigate"}
    async with session.get(url, headers=headers, proxy=proxy, timeout=aiohttp.ClientTimeout(total=20)) as r:
        if r.status != 200:
            raise ThreadsError(f"Threads ответил {r.status}")
        page = await r.text()
    items = parse_page(page, post_code(url))
    if not items:
        raise ThreadsError("В посте не нашлось видео или фото")
    return items
