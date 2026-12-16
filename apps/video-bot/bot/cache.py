"""Кэш file_id: одно и то же видео второй раз отправляется мгновенно, без скачивания."""
import asyncio
import json
import sqlite3
import time
from pathlib import Path


class FileCache:
    def __init__(self, path: Path):
        path.parent.mkdir(parents=True, exist_ok=True)
        self._db = sqlite3.connect(path, check_same_thread=False, isolation_level=None)
        self._db.execute("PRAGMA journal_mode=WAL")
        self._db.execute(
            "CREATE TABLE IF NOT EXISTS media (key TEXT PRIMARY KEY, payload TEXT NOT NULL, ts INTEGER NOT NULL)"
        )
        self._lock = asyncio.Lock()

    async def get(self, key: str) -> list[dict] | None:
        async with self._lock:
            row = await asyncio.to_thread(
                lambda: self._db.execute("SELECT payload FROM media WHERE key=?", (key,)).fetchone()
            )
        return json.loads(row[0]) if row else None

    async def put(self, key: str, items: list[dict]) -> None:
        payload = json.dumps(items)
        async with self._lock:
            await asyncio.to_thread(
                self._db.execute,
                "INSERT OR REPLACE INTO media(key, payload, ts) VALUES (?,?,?)",
                (key, payload, int(time.time())),
            )

    async def delete(self, key: str) -> None:
        async with self._lock:
            await asyncio.to_thread(self._db.execute, "DELETE FROM media WHERE key=?", (key,))
