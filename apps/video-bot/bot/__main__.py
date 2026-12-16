import asyncio
import logging

import aiohttp
from aiogram import Bot, Dispatcher
from aiogram.client.default import DefaultBotProperties
from aiogram.client.session.aiohttp import AiohttpSession
from aiogram.client.telegram import TelegramAPIServer
from aiogram.enums import ParseMode

from .cache import FileCache
from .config import Config
from .downloader import Downloader
from .handlers import State, router


async def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    cfg = Config()
    cfg.data_dir.mkdir(parents=True, exist_ok=True)

    tg_session = AiohttpSession(timeout=600)
    if cfg.local_api_url:
        tg_session.api = TelegramAPIServer.from_base(cfg.local_api_url, is_local=False)
    bot = Bot(cfg.token, session=tg_session, default=DefaultBotProperties(parse_mode=ParseMode.HTML))

    connector = aiohttp.TCPConnector(limit=50, ttl_dns_cache=300)
    async with aiohttp.ClientSession(connector=connector) as http:
        state = State(cfg, Downloader(cfg, http), FileCache(cfg.db_path))
        dp = Dispatcher()
        dp.include_router(router)
        dp["app"] = state
        await bot.delete_webhook(drop_pending_updates=True)
        # handle_as_tasks: каждое сообщение обрабатывается параллельно, долгие загрузки не блокируют остальных.
        await dp.start_polling(bot, handle_as_tasks=True, allowed_updates=dp.resolve_used_update_types())


if __name__ == "__main__":
    try:
        import uvloop

        uvloop.install()
    except ImportError:
        pass
    asyncio.run(main())
