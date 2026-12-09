# Juice Ronin — что создать в Creator Hub

> 2026-12-08: renamed in game - update Name/Description in Creator Hub for these products (pachinko board -> juice stand; keys, ids and prices unchanged): `peg_dup` Twin Lantern, `peg_ref` Gourmet Lantern, `peg_bomb` Firework Lantern, `boost_lucky` Rush Hour, `skin_board_dark` Night Street, `skin_board_bamboo` Bamboo Street, `skin_board_marble` Stone Street, `luckybin` (pass) Golden Daimyo.

Все покупки уже работают в коде. Пока у товара `id = 0`, в Studio он выдаётся бесплатно (тест), а в живой игре кнопка показывает SOON.
Создай товар в Creator Hub → твоя игра → Monetization, скопируй ID и впиши его в `src/ReplicatedStorage/JuiceRonin/Premium.luau` вместо `id = 0` у нужного ключа. Потом пересобери (`python tools/build.py`) и опубликуй.

Иконки товаров для Creator Hub можно сделать скриншотами из игры (окно STORE).

## Developer Products (Monetization → Developer Products)

| Ключ в Premium.luau | Название | Цена R$ | Что даёт |
|---|---|---|---|
| `continue` | One More Try | 19 | +5 stamina, keep hunting. |
| `armor` | Start Armor | 10 | Stamina stops draining for 6 sec at the start. |
| `cards3` | Boost Pack | 25 | Start a run with 3 boost cards. |
| `reroll` | Reroll | 5 | New boost cards to pick from. |
| `summon` | Summon Boss | 25 | The big fruit comes right now. |
| `seeds10` | Seed Bag | 25 | 10 golden seeds. |
| `seeds50` | Seed Sack | 99 | 50 golden seeds. |
| `seeds200` | Seed Chest | 349 | 200 golden seeds. |
| `coins` | Coin Pack | 35 | About 10 minutes of income. |
| `crate` | Juice Crate | 15 | +40 bottles of your best fruit. |
| `squeeze` | Squeeze All | 10 | Juice the whole stock at once. |
| `peg_dup` | Twin Lantern | 35 | Customers under it bring a friend: +1 bottle. |
| `peg_ref` | Gourmet Lantern | 49 | Customers buy the next fruit. |
| `peg_bomb` | Firework Lantern | 75 | Bursts: nearby lanterns pay. |
| `boost_coins` | X2 Coins 15M | 35 | Double coins for 15 minutes. |
| `boost_seeds` | X2 Seeds 15M | 35 | Double golden seeds for 15 minutes. |
| `boost_lucky` | Rush Hour | 49 | Rich customers come more often for 15 min. |

### Скины (тоже Developer Products, по одному на каждый)

Ключ: `skin_<слот>_<id>`. Цены: самурай 149, меч 99, сок 79, бутылки 79, доска 99, стена 99, рамка 49.

| Ключ | Название |
|---|---|
| `skin_samurai_ninja` | Ninja |
| `skin_samurai_knight` | Knight |
| `skin_samurai_cat` | Cat Samurai |
| `skin_samurai_gold` | Golden Ronin |
| `skin_samurai_triple` | Three Blades |
| `skin_sword_fire` | Fire Slash |
| `skin_sword_ice` | Ice Slash |
| `skin_sword_rainbow` | Rainbow Slash |
| `skin_juice_neon` | Neon Juice |
| `skin_juice_gold` | Gold Juice |
| `skin_juice_confetti` | Confetti |
| `skin_bottle_glass` | Clear Glass |
| `skin_bottle_gold` | Gold Bottles |
| `skin_bottle_glow` | Glow Bottles |
| `skin_board_dark` | Night Street |
| `skin_board_bamboo` | Bamboo Street |
| `skin_board_marble` | Stone Street |
| `skin_wall_dark` | Dark Wall |
| `skin_wall_bamboo` | Bamboo Wall |
| `skin_wall_marble` | Marble Wall |
| `skin_frame_gold` | Gold Frame |
| `skin_frame_fire` | Fire Frame |
| `skin_frame_ice` | Ice Frame |

## Game Passes (Monetization → Passes)

| Ключ | Название | Цена R$ | Что даёт |
|---|---|---|---|
| `x2coins` | X2 Coins | 249 | Double coins forever. |
| `autohunt` | Auto Hunt | 299 | The samurai hunts by himself. Toggle in the hunt. |
| `nightshift` | Night Shift+ | 179 | The stand works while you're away, x2 income. |
| `spout` | Extra Spout | 129 | +1 bottle spout from day one. |
| `twin` | Shadow Twin | 199 | A shadow twin slices with you from the start. |
| `dragon` | Paper Dragon | 299 | Dragon scrolls appear from the start. |
| `reroll_pass` | +1 Reroll | 99 | +1 card reroll every run. |
| `star` | Starting Star | 149 | Every run starts with a boost card pick. |
| `luckybin` | Golden Daimyo | 149 | A golden lord visits often and pays at least x5. |
| `vendor` | Seed Vendor | 99 | Seed vending machine from the start. |
| `fast` | Fast Juicer | 99 | The juicer works twice as fast. |
| `vip` | Vip | 449 | x1.5 coins and seeds, x2 daily reward, gold name. |

## Подписка (Monetization → Subscriptions)

| Ключ | Название | Цена | Что даёт |
|---|---|---|---|
| `Premium.Subscription.id` (строка вида `EXP-...`) | Juice Club | тариф $2.99 в месяц (цена подписки задаётся в деньгах, не в Robux; текст цены — `price` в Premium.luau) | каждый день +5 семян, x1.5 монет, пропущенный день не сбрасывает серию, цветной ник |

Подписки доступны не всем аккаунтам: нужна проверка возраста или личности. Если раздела нет, оставь `id = ""`, кнопка будет SOON.

## Перед продажей
- Включи **Enable Studio Access to API Services** только если хочешь тестировать DataStore из Studio. Сервер игры в Studio и так хранит всё в памяти.
- Покупки обрабатывает `MarketplaceService.ProcessReceipt` на сервере: начисление запоминается по `PurchaseId`, повторно не выдаётся, при сбое сохранения Roblox повторит запрос.
- Семена, купленные за Robux, начисляются через подтверждение. Сервер не даёт семенам в сохранении расти быстрее 60 в минуту, кроме покупок и ежедневной награды.
- Монеты пока считает клиент. Подделка монет испортит таблицу рекордов, но не покупки.
