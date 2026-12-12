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

## Структура

- `NowApp/App/` — точка входа и вкладки.
- `NowApp/Core/` — сеть, Keychain, цвета, хаптика, локализация. Большая часть скопирована из Perkly iOS без изменений, в шапке каждого файла это отмечено.
- `NowApp/Models/` — `Event` (копия из Perkly) и `Moment` (время «идёт сейчас», окна «Сейчас / Сегодня / Вечером / Выходные»).
- `NowApp/Services/` — `EventsService` (копия), упрощённый `AuthService`, `NowLocationProvider`.
- `NowApp/Features/` — экраны: вход, лента «Сейчас», карта, «Мой план», профиль.

## Что дальше (этап 2)

- Эндпоинт `GET /moments` на backend: события, Topka-посты и активные офферы с адресом в одном формате, фильтр по времени и радиусу. Пока лента берёт `GET /events` и фильтрует по времени на клиенте.
- Своя иконка и цветовая схема, чтобы приложение не выглядело копией Perkly (правило App Store 4.3).
- Вынести общий код с Perkly в Swift Package.
