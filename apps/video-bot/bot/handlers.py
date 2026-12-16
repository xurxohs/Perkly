import asyncio
import logging
import secrets
from collections import defaultdict
from contextlib import suppress

from aiogram import F, Router
from aiogram.enums import ChatAction, ChatType
from aiogram.exceptions import TelegramBadRequest
from aiogram.filters import CommandStart
from aiogram.types import (
    CallbackQuery, FSInputFile, InlineKeyboardButton, InlineKeyboardMarkup,
    InputMediaPhoto, InputMediaVideo, Message,
)
from aiogram.utils.chat_action import ChatActionSender

from .cache import FileCache
from .config import Config
from .downloader import DownloadError, Downloader, MediaFile
from .links import cache_key, clean_url, find_urls, platform_of

log = logging.getLogger(__name__)
router = Router()

START_TEXT = (
    "Пришлите ссылку на видео из <b>YouTube</b>, <b>Instagram</b> (Reels, посты, карусели) "
    "или <b>Threads</b>, и я пришлю файл.\n\n"
    "Для YouTube можно выбрать качество или только звук."
)

YT_VARIANTS = {"360": (360, False), "720": (720, False), "1080": (1080, False), "audio": (None, True)}


class State:
    """Общие объекты бота: очередь, кэш, блокировки."""

    def __init__(self, cfg: Config, downloader: Downloader, cache: FileCache):
        self.cfg = cfg
        self.dl = downloader
        self.cache = cache
        self.sem = asyncio.Semaphore(cfg.max_parallel)
        self.key_locks: defaultdict[str, asyncio.Lock] = defaultdict(asyncio.Lock)
        self.user_active: defaultdict[int, int] = defaultdict(int)
        self.pending_yt: dict[str, str] = {}  # короткий id кнопки -> url


def _yt_keyboard(token: str) -> InlineKeyboardMarkup:
    b = lambda text, v: InlineKeyboardButton(text=text, callback_data=f"yt:{token}:{v}")
    return InlineKeyboardMarkup(inline_keyboard=[
        [b("360p", "360"), b("720p", "720"), b("1080p", "1080")],
        [b("🎵 Только звук", "audio")],
    ])


@router.message(CommandStart())
async def start(message: Message) -> None:
    await message.answer(START_TEXT)


@router.message(F.text | F.caption)
async def on_link(message: Message, app: State) -> None:
    urls = [u for u in find_urls(message.text or message.caption) if platform_of(u)]
    if not urls:
        if message.chat.type == ChatType.PRIVATE:
            await message.answer("Не вижу ссылки на YouTube, Instagram или Threads.")
        return
    for url in urls[:3]:
        platform = platform_of(url)
        if platform == "youtube" and message.chat.type == ChatType.PRIVATE:
            token = secrets.token_urlsafe(6)
            app.pending_yt[token] = url
            if len(app.pending_yt) > 5000:  # не даём словарю расти бесконечно
                app.pending_yt.pop(next(iter(app.pending_yt)))
            await message.reply("Какое качество?", reply_markup=_yt_keyboard(token))
        else:
            # В группах YouTube сразу в 720p, без кнопок.
            height = 720 if platform == "youtube" else None
            await process(message, app, url, platform, height=height, audio=False,
                          variant="720" if height else "auto")


@router.callback_query(F.data.startswith("yt:"))
async def on_quality(cb: CallbackQuery, app: State) -> None:
    _, token, variant = cb.data.split(":", 2)
    url = app.pending_yt.get(token)
    if not url or variant not in YT_VARIANTS:
        await cb.answer("Ссылка устарела, пришлите её ещё раз", show_alert=True)
        return
    await cb.answer()
    height, audio = YT_VARIANTS[variant]
    with suppress(TelegramBadRequest):
        await cb.message.delete()
    target = cb.message.reply_to_message or cb.message
    await process(target, app, url, "youtube", height=height, audio=audio, variant=variant,
                  user_id=cb.from_user.id)


async def process(message: Message, app: State, url: str, platform: str, *, height: int | None,
                  audio: bool, variant: str, user_id: int | None = None) -> None:
    uid = user_id or (message.from_user.id if message.from_user else message.chat.id)
    key = cache_key(url, platform, variant)

    # 1) Мгновенный ответ из кэша file_id.
    if cached := await app.cache.get(key):
        if await _send_cached(message, cached):
            return
        await app.cache.delete(key)

    if app.user_active[uid] >= app.cfg.max_per_user:
        await message.reply("Подождите, предыдущее видео ещё скачивается.")
        return
    app.user_active[uid] += 1
    status = await message.reply("⏳ В очереди…" if app.sem.locked() else "⏳ Скачиваю…")
    try:
        # 2) Одна ссылка от многих людей одновременно скачивается один раз.
        async with app.key_locks[key]:
            if cached := await app.cache.get(key):
                if await _send_cached(message, cached):
                    return
            async with app.sem:
                with suppress(TelegramBadRequest):
                    await status.edit_text("⏳ Скачиваю…")
                job_dir, files = await app.dl.fetch(clean_url(url), platform, height, audio)
            try:
                with suppress(TelegramBadRequest):
                    await status.edit_text("📤 Отправляю…")
                action = ChatAction.UPLOAD_VOICE if audio else ChatAction.UPLOAD_VIDEO
                async with ChatActionSender(bot=message.bot, chat_id=message.chat.id, action=action):
                    sent = await _send_files(message, files)
                await app.cache.put(key, sent)
            finally:
                app.dl.cleanup(job_dir)
    except DownloadError as e:
        with suppress(TelegramBadRequest):
            await status.edit_text(f"❌ {e}")
        status = None
    except Exception:
        log.exception("failed: %s", url)
        with suppress(TelegramBadRequest):
            await status.edit_text("❌ Что-то пошло не так. Попробуйте ещё раз.")
        status = None
    finally:
        app.user_active[uid] -= 1
        if app.user_active[uid] <= 0:
            app.user_active.pop(uid, None)
        lock = app.key_locks.get(key)
        if lock and not lock.locked():
            app.key_locks.pop(key, None)
        if status:
            with suppress(TelegramBadRequest):
                await status.delete()


async def _send_files(message: Message, files: list[MediaFile]) -> list[dict]:
    """Отправляет файлы и возвращает их file_id для кэша."""
    caption = "via @" + (await message.bot.me()).username
    if len(files) == 1:
        f = files[0]
        if f.kind == "audio":
            m = await message.reply_audio(FSInputFile(f.path), title=f.title, performer=f.performer,
                                          duration=f.duration or None, caption=caption)
            return [{"kind": "audio", "id": m.audio.file_id}]
        if f.kind == "photo":
            m = await message.reply_photo(FSInputFile(f.path), caption=caption)
            return [{"kind": "photo", "id": m.photo[-1].file_id}]
        m = await message.reply_video(
            FSInputFile(f.path), width=f.width or None, height=f.height or None,
            duration=f.duration or None, thumbnail=FSInputFile(f.thumb) if f.thumb else None,
            supports_streaming=True, caption=caption,
        )
        return [{"kind": "video", "id": m.video.file_id}]

    group = []
    for i, f in enumerate(files):
        cap = caption if i == 0 else None
        if f.kind == "photo":
            group.append(InputMediaPhoto(media=FSInputFile(f.path), caption=cap))
        else:
            group.append(InputMediaVideo(
                media=FSInputFile(f.path), width=f.width or None, height=f.height or None,
                duration=f.duration or None, thumbnail=FSInputFile(f.thumb) if f.thumb else None,
                supports_streaming=True, caption=cap,
            ))
    msgs = await message.reply_media_group(group)
    return [
        {"kind": "photo", "id": m.photo[-1].file_id} if m.photo else {"kind": "video", "id": m.video.file_id}
        for m in msgs
    ]


async def _send_cached(message: Message, items: list[dict]) -> bool:
    try:
        caption = "via @" + (await message.bot.me()).username
        if len(items) == 1:
            it = items[0]
            send = getattr(message, f"reply_{it['kind']}")
            await send(it["id"], caption=caption)
        else:
            group = [
                (InputMediaPhoto if it["kind"] == "photo" else InputMediaVideo)(
                    media=it["id"], caption=caption if i == 0 else None
                )
                for i, it in enumerate(items)
            ]
            await message.reply_media_group(group)
        return True
    except TelegramBadRequest:
        return False
