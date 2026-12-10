# Juice Ronin — как устроен код

Короткая карта для тех, кто открывает проект впервые. Здесь описано, что делает каждый файл, как они связаны и где искать нужное. Обязательные правила (визуал, управление, монетизация, баланс) — в [CONTRACT.md](../CONTRACT.md), здесь они не повторяются.

## 1. Общая схема

```mermaid
flowchart TB
    subgraph C["КЛИЕНТ (вся игра считается здесь)"]
        GC["Game.client.luau<br/>цикл кадра, ввод, ctx, сохранение"]
        GC --> SC["Сцена: Menu / Hunt / Shop"]
        SC --> OV["Окна (Overlay): Daily, Quests, Blades,<br/>Rebirth, Settings, Leaderboard, Store,<br/>Tree, MapPanel"]
        SC --> CV["Canvas (480×270 u32-буфер)"]
        OV --> CV
        CV --> EI["EditableImage → ImageLabel во весь экран"]
    end
    subgraph R["ОБЩИЕ МОДУЛИ"]
        CFG["Config — баланс, Config.stats, Config.newData"]
        ART["Art / Sprites / Font / Fx — рисование"]
        PRM["Premium — каталог Robux"]
        FNL["Funnels — шаги аналитики"]
        TUT["Tutorial — шаги обучения"]
    end
    subgraph S["СЕРВЕР Main.server.luau (хранит то, что нельзя доверить клиенту)"]
        DS[("JuiceRonin_v2<br/>сохранение")]
        PS[("JuiceRonin_premium_v2<br/>покупки, токены, чеки")]
        OB[("JuiceRonin_earned_v2<br/>лидеры")]
        BS[("JuiceRonin_badges_v2")]
        MK["ProcessReceipt / пассы / подписка"]
        AN["AnalyticsService"]
    end
    SC --> CFG
    SC --> ART
    GC <-->|"Load (RF), Save (RE)"| DS
    GC <-->|"Premium (RE), PremiumGet (RF),<br/>UseToken (RE), Ack (RE)"| PS
    MK --> PS
    GC <-->|"Daily (RF), Leaderboard (RF)"| OB
    GC -->|"Track (RE)"| AN
```

**Сохранения надёжны (2026-12-09).** Перед чтением сервер берёт блокировку игрока. Если прочитать сохранение не удалось, клиент ждёт на экране LOADING YOUR SAVE, а сервер ничего за этого игрока не пишет. Пустые данные никогда не затирают настоящие.

**Кому что доверено.** Симуляция идёт на клиенте, поэтому сохранение пишет клиент. Сервер владеет тем, что стоит денег или влияет на других игроков:
- Robux-состояние: пассы, бусты, токены, скины, ожидающие выдачи, чеки. Оно лежит в отдельном хранилище.
- Серия ежедневной награды (`data.daily`).
- Скорость роста семян, потому что семена продаются за Robux.
- Проверка шагов воронки и лимит частоты.

## 2. Кадр от начала до конца

```mermaid
sequenceDiagram
    participant RS as RenderStepped
    participant G as Game.client
    participant S as Сцена
    participant C as Canvas
    participant I as EditableImage
    RS->>G: frame(dt)
    G->>G: собрать input (x, y, pressed, keys, touch, device), PadNav
    G->>S: scene:update(min(dt, 1/20), input)
    G->>S: scene:draw(canvas)
    S->>C: copyFrom фона, blit спрайтов, text, panel, button
    G->>C: шторка (goWipe), полоса ошибки, если сцена упала
    C->>I: present() — WritePixelsBuffer
    G->>G: прошло > 8 с и есть изменения → save(true)
```

## 3. Объект `ctx` (передаётся каждой сцене)

| Поле | Что делает |
|---|---|
| `ctx.data` | Таблица сохранения. Меняй поля напрямую, потом вызывай `ctx.save()`. Все поля перечислены в `Config.newData()`. |
| `ctx.save(now?)` | Помечает сохранение грязным; `true` — отправить на сервер сразу. |
| `ctx.stats(run?)` | `Config.stats(data, run)`: все итоговые числа (урон, стамина, шансы) с учётом дерева, мечей, перерождения, карточек забега и пассов. |
| `ctx.go(name, params)` / `ctx.goWipe(...)` | Сменить сцену сразу / с пиксельной шторкой. Имена: `"Menu"`, `"Hunt"`, `"Shop"`. |
| `ctx.sfx(name)`, `ctx.music(track)` | Звук из общего листа и музыка (`"theme"`, `"hunt"`, `"boss"`). |
| `ctx.premium` | Robux-состояние, присланное сервером. `ctx.has(key)`, `ctx.boostLeft(key)`. |
| `ctx.buy(key)`, `ctx.useToken(key)`, `ctx.canBuy(key)` | Покупка через MarketplaceService и трата токена (сервер подтверждает). |
| `ctx.cosmetic(slot)` | Надетый скин. |
| `ctx.track(...)` | Шаг воронки → сервер (вызывается только из `Funnels`). |
| `ctx.request(...)` | Запрос к серверу (ежедневная награда, лидеры). |

## 4. Сцены

### Scenes/Hunt.luau — охота (самый большой файл)
Самурай ходит за курсором (или стиком) и рубит фрукты сам, когда они в досягаемости. Стамина тает каждую секунду; на 0 охота кончается.

**Длинная охота (2026-12-10):** стамина тает медленно, но всё быстрее с часами охоты (`self.ht`, `drainRate`); убийства подряд (`combo`, `comboKill`) возвращают стамину, вместе с Second Wind не больше 75% расхода. Фрукты карты открываются по часам, от слабых к сильным (`openness`, `pickFruit`), спавн ускоряется. Гнилые фрукты (`spawnRotten`, вид `"rotten"`) ползут к самураю и кусают стамину (`bite`); их можно срубить. Подробно: `CONTRACT.md` → Long hunts.

Состояния `self.state`:

```mermaid
stateDiagram-v2
    [*] --> play: enter (приземление самурая)
    play --> draft: подобрана Power Star (3 карточки)
    draft --> play: карточка выбрана
    play --> over: стамина = 0
    over --> offer: ONE MORE TRY (с 4-й охоты, не в туториале, есть повод)
    offer --> play: +5 стамины (Robux / токен)
    offer --> results: отказ или таймер
    over --> results
    results --> [*]: commit() → Shop или новая охота
```

Где что искать:
- `enter` — сброс забега, перенос квоты и HP босса с прошлой охоты (`data.quota`, `data.bossLeft`), бонусы новичка.
- `recalc` — пересчёт `self.s = ctx.stats(run)` и весов фруктов (после карточки или покупки).
- `spawnFruit`, `spawnItem`, `spawnBoss`, `spawnRotten` — появление фруктов, предметов, босса и гнилых фруктов.
- `slash`, `damageAt`, `kill` — удар, урон и смерть фрукта: лут, квота, XP, семена, «Second Wind».
- `addXp` — шкала опыта → Power Star → `openDraft` → `dealCards` / `pickCard`.
- `killBoss` — награда, новая карта, меч, очистка квоты.
- `outOfStamina` → `openOffer` / `openResults` → `commit` (лут в `data.stock`, `data.runs += 1`).
- `draw*` — поле, HUD, туториал, карточки, окно предложения, итоги.

### Scenes/Shop.luau — соковыжималка и ларёк
Цепочка: фрукты из `data.stock` летят в бункер → соковыжималка делает бутылки → самурай бросает их покупателям на улице → покупатели платят (множитель типа покупателя, фонари над ними) → монеты.

Ларёк же держит окна: дерево улучшений, выбор карты, автомат семян, магазин Robux, квесты, мечи, перерождение, ежедневная награда, настройки.

Старые имена в сохранении остались от доски-пачинко: `d.pegs` — фонари, `d.bins` — множители типов покупателей, `d.recycleBin` — тип «сборщика».

- `enter` — расчёт дохода за время отсутствия (Night Shift), раскладка улицы.
- `juiceStep`, `addBottle` — работа соковыжималки.
- `pickKind` и прочие — выбор покупателя, бросок, оплата.
- `buyCard` — карточки за семена в автомате.
- `treeBuy` — покупка узла дерева (вызывает `Tree`).

### Scenes/Menu.luau — титульный экран
Фон: фрукты падают и разрезаются. Кнопки PLAY / CONTINUE / NEW GAME; NEW GAME спрашивает подтверждение и сохраняет пройденные шаги онбординга.

## 5. Аннотации к файлам

### Ядро и рисование

| Файл | Назначение | Главное API |
|---|---|---|
| `Canvas.luau` | Один пиксельный буфер на весь кадр. Кроме `present()` не зовёт никаких Roblox API. | `px`, `rect`, `shade`, `line`, `disc`, `ring`, `blit(spr, x, y, {scale, rot, flip, flash, alpha})`, `text`, `panel`, `button`, `bar`, `present` |
| `Font.luau` | Свой жирный пиксельный шрифт 5×7 в двух размерах, только прописные (строчная `x` — знак множителя). | `Font.num(n)` → `"1.2K"`, `width`, `draw` |
| `Fx.luau` | Частицы, всплывающие числа, дуги ударов, кольца, тряска экрана. | `burst`, `spray`, `number`, `arc`, `ring`, `shake`, `update`, `draw` |
| `Art.luau` | Расшифровка спрайтов, процедурные фоны (поле, стена), самурай, бутылки, скины. | `Art.get`, `Art.icon`, `Art.field`, `Art.wall`, `Art.samurai`, `Art.bottle` |
| `Sprites.luau` | **Сгенерирован** `tools/art.py`, руками не править. | — |
| `Street.luau` | Улица ларька: фон запекается один раз, фонари, покупатели и самурай рисуются каждый кадр. | `bakeBackdrop`, `drawLantern`, `drawCustomer`, `drawSamurai` |
| `Sfx.luau` / `SfxMap.luau` | Все звуки — один аудиофайл, каждый эффект — свой отрезок (`PlaybackRegion`). `SfxMap` **сгенерирован** `tools/sfx.py`. | `Sfx.play`, `Sfx.music`, `Sfx.setVolumes` |

### Данные и правила

| Файл | Назначение | Главное API |
|---|---|---|
| `Config.luau` | **Весь баланс**: фрукты, 22 карты (квота, HP босса, трата стамины, награда; для карт 6-22 квоту умножает `LATE_QUOTA`, HP босса задаёт `LATE_BOSS_HP`), дерево, карточки, мечи, квесты, перерождение, формат сохранения. | `Config.stats(data, run)`, `Config.fruitWeights`, `Config.nodeCost`, `Config.newData`, `Config.doRebirth`, `Config.dailyReward` |
| `Premium.luau` | Каталог Robux (продукты, пассы, подписка, скины), общий для клиента и сервера. `id = 0` — товар ещё не создан: в Studio выдаётся бесплатно, в живой игре кнопка показывает SOON. | `Premium.find`, `Premium.newState`, `Premium.apply(stats, state)` |
| `Tutorial.luau` | Обучение первой сессии: одна стрелка и одна строка за раз. `data.tut` = 1…5, 99 — пройдено. | `Tutorial.step`, `active`, `set`, `finish`, `arrow`, `label` |
| `Funnels.luau` | Шаги воронок для Creator Hub → Analytics. Клиент только называет шаг, сервер проверяет и пишет. Онбординг идёт строго по порядку. | `Funnels.ob(ctx, key)`, `Funnels.step(ctx, funnel, n)`, `repair`, `markLegacy` |

### Окна (все на общей базе `Overlay.luau`)

`Overlay` даёт затемнение, выезжающую панель с заголовком и крестиком. Нажатие засчитывается, когда палец или кнопка опущены и подняты на одной цели. Закрывают окно Esc, ButtonB и тап мимо панели. Пока окно открыто, оно забирает весь ввод.

| Файл | Окно |
|---|---|
| `Tree.luau` | Дерево улучшений: панорама перетаскиванием, подсказка по наведению или первому тапу, покупка по клику или второму тапу. |
| `MapPanel.luau` | Выбор карты, 22 карты на страницах по 8. |
| `Store.luau` | Магазин Robux: вкладки BOOSTS / PASSES / SKINS, состояния кнопок (OWNED, EQUIP, SOON, USE (N)), всплывающее сообщение о покупке. |
| `Daily.luau` | Ежедневная награда: полоса из 7 дней, CLAIM, отсчёт до следующей. Серию хранит сервер. |
| `Quests.luau` | Квесты-вехи с прокруткой и кнопкой CLAIM. |
| `Blades.luau` | 9 мечей: экипировка, замки «BEAT <MAP> BOSS». |
| `Rebirth.luau` | Перерождение: что сбросится, что останется, новые множители. |
| `Settings.luau` | Схема управления для каждого устройства (cursor / move), звук и музыка; первый запуск спрашивает схему. |
| `Leaderboard.luau` | Топ-10 по всем заработанным монетам. |
| `PadNav.luau` | Не окно: фокус для геймпада вместо курсора. Крестовина двигает фокус к ближайшей кнопке, A нажимает. |

### Точки входа

| Файл | Назначение |
|---|---|
| `StarterPlayerScripts/Game.client.luau` | Создаёт EditableImage и масштаб без сглаживания (с учётом safe area на телефонах). Загружает сохранение (`Load`), чинит старые сохранения, собирает `ctx`, ведёт цикл кадра, ввод, автосохранение раз в 8 с, обработку выдачи покупок (`appliedGrants`). |
| `ServerScriptService/Main.server.luau` | Хранилища и сессия игрока: блокировка `lock_<id>`, чтение с повторами, `Load` отвечает `(data, "ok"/"error")`. `Save` с проверками: семена, лидеры, бесконечные числа, размер. `ProcessReceipt` с памятью чеков и откатом при сбое. Пассы и подписка, токены (`UseToken`), подтверждение выдачи (`Ack`, только после записи сохранения), ежедневная награда, лидеры (кэш 60 с), воронки (`Track`, ограничение 20 событий и 2/с). При выходе и закрытии сервер ждёт последних записей. В Studio всё только в памяти; `DevGrant` выдаёт товары без id для теста. |

## 6. Сохранение (`ctx.data`)

Полный список с комментариями — `Config.newData()`. Основное:

- **Прогресс:** `money`, `seeds`, `stock` (фрукты ждут соковыжималку), `tree` (уровни узлов), `map`, `unlocked`, `bosses`, `runs`, `rebirths`, `blades`, `blade`.
- **Ларёк:** `pegs` (фонари), `bins` (множители покупателей), `lastSeen` (для дохода за время отсутствия).
- **Перенос между охотами (2026-12-09):** `quota[map]` и `bossLeft[map]` — набранная квота и доля HP сбежавшего босса.
- **Служебное:** `tut` (обучение), `ob` / `obp` (шаги онбординга отправлены / ждут очереди), `settings`, `daily` (владеет сервер), `quests`, `counters`, `earned` (для лидеров), `appliedGrants`.

Новое поле: добавь его со значением по умолчанию в `Config.newData()`. Старые сохранения дополняются при загрузке в `Game.client.luau`.

## 7. Инструменты (`tools/`)

| Файл | Что делает |
|---|---|
| `build.py` | Сборка без Rojo в `build/JuiceRonin.rbxlx` и проверка синтаксиса всех файлов через `luau.exe`. |
| `shot.py` | Тест без Studio: склеивает все модули, запускает сценарий из `tools/shots/` в `luau.exe` и сохраняет кадры PNG. В сценарии доступны `ctx`, `frames(n)`, `move`, `click`, `device`, `shot("имя")`. |
| `server_test.py` | Тест серверного скрипта без Studio: поддельные DataStore с отказами по заказу, виртуальные часы. `python tools/server_test.py tools/server/save_safety.luau` должен напечатать `SAVE SAFETY OK`. |
| `shots/*.luau` | Сценарии. Проверочные печатают `... OK` или `FAIL`: `first10`, `funnels`, `sfx_events`, `hunt_premium`, `balance22` и другие. `progression` — бот играет с нуля все 22 карты и печатает, сколько охот ушло на карту и сколько длился босс (темп: карты 6-22 по 3-8 охот, вся игра ~3 ч). |
| `art.py` | Генератор всего пиксель-арта → `Sprites.luau` + лист спрайтов. |
| `sfx.py` | Синтез 8-битных звуков и музыки → `.ogg` + `SfxMap.luau`. |
| `studio_sync.py` | Заливает `src/` в уже открытый Studio без нового окна. |
| `studio_test.py` | Один прогон Play в Studio со снимками экрана. |
| `apply_ids.py` | Переносит id товаров из `IDS.txt` в `Premium.luau`. |
| `create_products.py` | Создаёт товары через Open Cloud. Ключ берётся из переменной окружения `ROBLOX_API_KEY`, в файлы не пишется. |
| `thumbs.py` | Обложки 1920×1080 и иконка 512×512 из скриншотов. |
