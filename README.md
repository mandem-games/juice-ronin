# Juice Ronin

Игра для Roblox: пиксельная рубка фруктов с прокачкой (жанр «slice and upgrade»). Самурай рубит фрукты на поле, пока не кончится стамина. Из фруктов давят сок, сок продают на уличном ларьке, а монеты уходят на дерево улучшений. На каждой карте есть босс — большой фрукт, победа над ним открывает следующую карту. Всего 22 карты, есть перерождение (Rebirth) с множителями.

Весь кадр рисуется в одну пиксельную картинку 480×270 (EditableImage) и растягивается без сглаживания. Roblox-интерфейс (Frame, TextLabel) для игры не используется вообще: кнопки, текст и панели тоже рисуются пикселями.

- Подробная схема и аннотации к каждому файлу: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
- Правила для всех, кто пишет код (обязательные): [CONTRACT.md](CONTRACT.md).
- Последняя оценка игры: [docs/Оценка_2026-12-09.md](docs/Оценка_2026-12-09.md).

## Схема

```mermaid
flowchart LR
    subgraph Client["Клиент — StarterPlayerScripts/Game.client.luau"]
        Loop["Цикл кадра<br/>RenderStepped"] --> Input["Ввод<br/>мышь / палец / геймпад"]
        Loop --> Scene{{"Текущая сцена"}}
        Scene --> Menu["Scenes/Menu<br/>титул"]
        Scene --> Hunt["Scenes/Hunt<br/>охота"]
        Scene --> Shop["Scenes/Shop<br/>сок + ларёк"]
        Shop --> Overlays["Окна поверх ларька:<br/>Tree, MapPanel, Store, Daily,<br/>Quests, Blades, Rebirth,<br/>Settings, Leaderboard"]
        Menu & Hunt & Shop & Overlays --> Canvas["Canvas<br/>буфер 480×270"]
        Canvas --> Image["EditableImage<br/>во весь экран"]
    end

    subgraph Shared["Общие модули — ReplicatedStorage/JuiceRonin"]
        Config["Config<br/>весь баланс и данные"]
        Premium["Premium<br/>каталог Robux"]
        Art["Art + Sprites<br/>спрайты"]
        Funnels["Funnels<br/>шаги аналитики"]
    end

    subgraph Server["Сервер — ServerScriptService/Main.server.luau"]
        Save[("DataStore<br/>сохранения")]
        Prem[("DataStore<br/>покупки")]
        Board[("OrderedDataStore<br/>лидеры")]
        Market["MarketplaceService<br/>ProcessReceipt"]
        Analytics["AnalyticsService<br/>воронки"]
    end

    Hunt & Shop -. "Config.stats()" .-> Config
    Client -- "Load / Save" --> Save
    Client -- "PremiumGet / UseToken / Ack" --> Prem
    Market --> Prem
    Prem -- "Premium (состояние)" --> Client
    Client -- "Leaderboard / Daily" --> Board
    Client -- "Track (шаг воронки)" --> Analytics
```

## Игровой цикл

```mermaid
flowchart LR
    M["Меню"] --> S["Ларёк"]
    S -- "GO HUNT" --> H["Охота<br/>рубим фрукты,<br/>копим квоту босса"]
    H -- "стамина = 0" --> R["Итоги охоты"]
    R -- "TO THE STAND" --> S
    S -- "соковыжималка → бутылки → покупатели" --> C["Монеты"]
    C -- "UPGRADES" --> T["Дерево улучшений"]
    T --> H
    H -- "квота полна" --> B["Босс"]
    B -- "победа" --> N["Новая карта + меч"]
    N --> H
```

## Где что лежит

```
src/
  ReplicatedStorage/JuiceRonin/    общие модули (клиент и сервер)
    Scenes/Menu, Hunt, Shop         три сцены
    Config.luau                     ВЕСЬ баланс: фрукты, карты, дерево, карточки, квесты, перерождение
    Canvas, Font, Fx, Art, Sprites  пиксельный рендер, шрифт, эффекты, спрайты
    Tree, MapPanel, Store, ...      окна поверх ларька
    Premium.luau                    товары за Robux (id из Creator Hub)
    Funnels.luau                    шаги воронок аналитики
  ServerScriptService/Main.server.luau     сохранения, покупки, ежедневная награда, лидеры, аналитика
  StarterPlayerScripts/Game.client.luau    цикл кадра, ввод, сохранение, переключение сцен
tools/                              генераторы арта и звука, сборка, тесты без Studio
  shots/*.luau                      сценарии тестов и скриншотов
thumbnails/                         обложки игры 1920×1080
docs/                               оценка игры и отчёты
CONTRACT.md                         правила кода и визуала (читать первым)
IDS.txt                             id товаров Creator Hub
MONETIZATION.md, DESCRIPTION.md     описание монетизации и страницы игры
```

## Как собрать и проверить

Нужен Python 3 с Pillow и `luau.exe` (путь задан в `tools/build.py` и `tools/shot.py`, переменная `LUAU`).

| Что | Команда |
|---|---|
| Проверить синтаксис и собрать place-файл | `python tools/build.py` → `build/JuiceRonin.rbxlx` |
| Тест сцены без Studio, со скриншотами | `python -X utf8 tools/shot.py tools/shots/hunt.luau` → `tools/out/shots/*.png` |
| Тест первых 10 минут | `python -X utf8 tools/shot.py tools/shots/first10.luau` (должно напечатать `FIRST10 OK`) |
| Тест длинной охоты (комбо, часы, гнилые фрукты) | `python -X utf8 tools/shot.py tools/shots/long_hunt.luau` (должно напечатать `LONG HUNT OK`) |
| Темп прогрессии (бот проходит 22 карты) | `python -X utf8 tools/shot.py tools/shots/progression.luau` (охоты на карту, время босса, минуты всего) |
| Тест сервера (сохранения, покупки, дыры) | `python -X utf8 tools/server_test.py tools/server/save_safety.luau` (должно напечатать `SAVE SAFETY OK`) |
| Перерисовать все спрайты | `python tools/art.py` → `Sprites.luau` |
| Пересобрать звуки и музыку | `python tools/sfx.py` → `tools/out/audio/*.ogg` + `SfxMap.luau` |
| Залить скрипты в открытый Studio | `python tools/studio_sync.py`, затем `studio_mcp.py seq build/steps.json` |
| Вписать id товаров из IDS.txt | `python tools/apply_ids.py` |
| Обложки 1920×1080 из скриншотов | `python tools/thumbs.py thumb` |

Rojo не нужен: `tools/build.py` сам раскладывает файлы по местам (`X.luau` → ModuleScript, `X.server.luau` → Script, `X.client.luau` → LocalScript).

## Важные правила (полностью — в CONTRACT.md)

- Всё рисуется в `Canvas`, никаких GUI-объектов Roblox. Полупрозрачность — только дизеринг, координаты — только целые.
- Баланс меняется только в `Config.luau`.
- Сохранение — таблица `ctx.data`: меняешь поле и вызываешь `ctx.save()`. Новое поле сначала добавь со значением по умолчанию в `Config.newData()`.
- В Studio DataStore не трогается: Play работает только в памяти, живые сохранения не портятся.
- Покупки за Robux выдаёт только сервер (`ProcessReceipt`), клиент только показывает.
- Проверяй себя тестом в `tools/shots/` и смотри скриншоты глазами.

Папки `build/`, `tools/out/` и `analysis/` в репозиторий не входят: первые две пересобираются командами выше, а `analysis/` — локальные заметки по механикам жанра.
