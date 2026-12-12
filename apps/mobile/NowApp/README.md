# Perkly Now (iOS)

Отдельное iOS-приложение про то, что происходит в городе прямо сейчас: события, вечеринки, скидки и акции рядом.
Работает на общем backend Perkly (`https://perkly.uz/api`) и с тем же аккаунтом. Свой сервер не нужен.

План продукта: https://claude.ai/artifact/9QtnjwfPab1XRohkyWz3hQ

## Запуск

```bash
cd apps/mobile/NowApp
xcodegen generate
open NowApp.xcodeproj
```

`NowApp.xcodeproj` генерируется из `project.yml` и в git не хранится.

## Локальный сервер с демо-данными

```bash
# backend: своя локальная база, например perkly_now_demo
cd apps/web/perkly/backend
export DATABASE_URL=postgresql://perkly:perkly@localhost:5432/perkly_now_demo NODE_ENV=development
npx prisma migrate deploy
ALLOW_LOCAL_SEED=true npm run now:demo          # события, вечеринки и скидки в Ташкенте
MOMENTS_INCLUDE_DEMO=true PORT=3011 HOST=0.0.0.0 npm run start:dev

# приложение, смотрящее на этот сервер
cd apps/mobile/NowApp && xcodegen generate
xcodebuild ... NOW_API_BASE_URL=http://$(scutil --get LocalHostName).local:3011
```

В Debug-сборке адрес сервера можно поменять и в приложении: «Профиль» → «Сервер». Демо-данные удаляются командой `npm run now:demo -- --remove`.

## Структура

- `NowApp/App/` — точка входа и вкладки.
- `NowApp/Core/` — сеть, Keychain, цвета, хаптика, локализация. Большая часть скопирована из Perkly iOS без изменений, в шапке каждого файла это отмечено.
- `NowApp/Models/` — `MomentItem` (ответ `GET /moments`), `Moment` (окна «Сейчас / Сегодня / Вечером / Выходные» и подписи времени), `Event` (копия из Perkly, для «Моего плана»).
- `NowApp/Services/` — `MomentsService` (`GET /moments`), `EventsService` (копия), упрощённый `AuthService`, `NowLocationProvider`.
- `NowApp/Features/` — экраны: вход, лента «Сейчас», карта, «Мой план», профиль.

## Данные

Лента и карта берут `GET /moments` (backend, модуль `src/moments`): события Perkly, Topka-посты, события парсера и активные офферы с координатами. Окна времени считаются по Ташкенту (UTC+5).

## Что дальше

- Своя иконка и цветовая схема, чтобы приложение не выглядело копией Perkly (правило App Store 4.3).
- Вынести общий код с Perkly в Swift Package.
