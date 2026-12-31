# Ассеты и лицензии

Музыка «Сигнал» и эффекты в `sounds/shift/` созданы для Hope Light. Мотив из четырёх нот повторяет стук обходчика и Маши. Четыре синхронные партии отвечают за мелодию смены, атмосферу тоннеля, поиск и погоню. Пятнадцать вариантов шагов охватывают кафель, щебень, металл, воду и доски. Генератор и инструкция по сборке находятся в `tools/audio/`. Модели «Пеленга-08» и дрезины создаёт `tools/art/railway.py`.

**Набор Hope Light** (`assets/hope_light_assets_extra/`) — модели, пиксельные текстуры и материалы,
сделанные для игры: кирпич, кафель, обстановка дежурки, станции, комнат и старой линии. Описание и
генераторы — внутри набора.

**Модели с [OpenGameArt](https://opengameart.org)** (текстуры уменьшены, материалы задаёт код):

| Где | Набор | Автор | Лицензия |
|---|---|---|---|
| Вагонетка, путь | [Mine Object collection](https://opengameart.org/content/mine-object-collection) | loafbrr_1 | CC0 |
| Ползуны | [Alien Bug Animated](https://opengameart.org/content/alien-bug-animated) | CDmir | CC0 |
| Прежняя модель паука | [Low Poly Spider (Glest)](https://opengameart.org/content/low-poly-spider-glest) | Wciow, John.d.h | [CC-BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/), изменённая `spider.glb` — на тех же условиях |
| «Другой» | [3D Horror Game Monster](https://opengameart.org/content/3d-horror-game-monster) | HorrorGameMaker.com | CC0 — анимации собраны в один файл |
| «Другой» (запасная модель) | [Angler Man 3D](https://opengameart.org/content/angler-man-3d) | piacenti | [CC-BY 3.0](https://creativecommons.org/licenses/by/3.0/), анимации добавлены |
| Слушатель | [Blind Hunter Creature](https://opengameart.org/content/blind-hunter-creature) | Mophs | [CC-BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) / [4.0](https://creativecommons.org/licenses/by-sa/4.0/), изменённая `listener.obj` — на тех же условиях |
| Декорации | [Train Kit](https://opengameart.org/content/train-kit) | Kenney | CC0 |
| Останки | [3D Dungeon Debris — Skull and Bones](https://opengameart.org/content/3d-dungeon-debris-skull-and-bones) | Paul Wortmann | CC0 |
| Горелка, канистра | [Containers Pack](https://opengameart.org/content/containers-pack) | loafbrr_1 | CC0 |
| Пистолет | [Pistol](https://opengameart.org/content/pistol-5) | loafbrr_1 | CC0 |
| Батарейка | [Lowpoly Survival Item Pack](https://opengameart.org/content/lowpoly-survival-item-pack) | artie31 | CC0 |
| Рация | [Radio](https://opengameart.org/content/radio-0) | laleksic | CC0 |
| Двойник | [Universal Base Characters](https://quaternius.com) (Standard) | Quaternius | CC0 |
| Таблетки | [Pills 3D models](https://opengameart.org/content/pills-3d-models) | mxc2 | CC0 |

**Присланные автором проекта** (лицензия — та, под которой их скачали; в архивах её не было):
мусор — Trash and Debris (`models/trash/`), скамья, урна, схема, плакаты и вагон метро — Metro PSX
(`models/metro_psx/`), прежняя модель паука-охотника — Huntsman Spider (`models/huntsman/`).

**Звуки и музыка с [OpenGameArt](https://opengameart.org)**, все CC0 (остальное синтезируется кодом):

| Где | Источник | Автор |
|---|---|---|
| Гул подземелья | [Loopable Dungeon Ambience](https://opengameart.org/content/loopable-dungeon-ambience) | JaggedStone |
| Капель | [Dripping water loop](https://opengameart.org/content/dripping-water-loop) | qubodup |
| Тёмный пэд | [Dark Ambience Loop](https://opengameart.org/content/dark-ambience-loop) | Iwan Gabovitch (qubodup) |
| Стоны | [Ghost Monster Voice Moaning & Growling](https://opengameart.org/content/ghost-monster-voice-moaning-growling) | qubodup |
| Крик | [Horror scream1](https://opengameart.org/content/horror-scream1) | Vinrax |
| Шипение | [Insect or alien scream](https://opengameart.org/content/insect-or-alien-scream) | qubodup |
| Пауки, голос «Другого» | [80 CC0 creature SFX](https://opengameart.org/content/80-cc0-creature-sfx) | rubberduck |
| Шаги, скрип | [50 RPG sound effects](https://opengameart.org/content/50-rpg-sound-effects) | Kenney |
| Тревога | [Panic mode](https://opengameart.org/content/panic-mode) | Breadman |
| Прежняя музыка меню, сохранена в исходниках | [At the End of Hope](https://opengameart.org/content/at-the-end-of-hope) | Emma_MA |
| Лязг, перекладины, щелчки, выстрел, подбор, сердце, дыхание, дождь, ветер, гул, капель, замок, бумага | [500 game sound effects](sounds/LICENSES-500-game-sfx.txt) — подборка CC0 (Kenney, qubodup, Iwan Gabovitch и др.) | см. LICENSES |

Английские реплики синтезированы с помощью Piper, модель en_US-libritts_r-medium (голоса 3, 6 и 9). Используется [LibriTTS-R, Koizumi et al.](https://www.openslr.org/141/) по лицензии [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Добавлены обработка рации и телефона, изменение высоты голоса и реверберация. Скрипт сборки английской дорожки — `tools/voice/english.py`. Музыка восьми смен и главного меню написана для игры, исходник — `tools/audio/night.py`.

Русские голоса диспетчера и Маши — нейросетевой синтез [Piper](https://github.com/rhasspy/piper).

**Шрифты** (`assets/fonts/`, [SIL OFL 1.1](https://openfontlicense.org)): [Oswald](https://github.com/googlefonts/OswaldFont)
(The Oswald Project Authors) — интерфейс, [PT Mono](https://www.paratype.com/public) (ParaType) — путевой лист и записки,
[Caveat](https://github.com/googlefonts/caveat) (The Caveat Project Authors) — дневник.
