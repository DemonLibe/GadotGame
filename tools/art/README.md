# Модели Hope Light 5.0

В игре используются готовые файлы в `models/` и `assets/hope_light_assets_extra/models/`. Для запуска достаточно Godot 4.3. Сцену, коридоры, случайные развилки и часть интерактивных деталей по-прежнему собирает Godot.

## Пересборка в Blender 4.3.2

Скрипт `rebuild.py` рассчитан на библиотеку из тега `v3.0.0`. Повторная обработка уже упрощённых сеток может исказить контур. Команды для Bash из корня репозитория сохраняют результат во временной папке и оставляют рабочие файлы на месте.

```bash
work=$(mktemp -d)
mkdir -p "$work/base"
git archive v3.0.0 models assets/hope_light_assets_extra/models | tar -xf - -C "$work/base"
blender --background --factory-startup --python-exit-code 1 --python tools/art/rebuild.py -- "$work/base" "$work/out" "$work/blend"
blender --background --factory-startup --python-exit-code 1 --python tools/art/fixtures.py -- "$work/out/models/station" "$work/blend"
git show 31819c5:models/other/other.glb > "$work/base-5.glb"
blender --background --factory-startup --python-exit-code 1 --python tools/art/sculpt.py -- "$work/base-5.glb" "$work/out/models/other/other.glb" "$work/blend/models/other/other.blend"
echo "$work"
```

- В `out/` лежат игровые файлы. Сохраняй структуру папок, включая `worker.bin` рядом с `worker.gltf`. В проекте уже есть настройки импорта и внешние текстуры.
- В `blend/` лежат 69 редактируемых сцен исходной библиотеки и `Proletarskaya.blend` с 61 модулем станции, дежурки, поезда, убежища и квартиры. Восемь моделей для нового эпизода, включая обе версии кровати, создаёт `channel.py`. Восемнадцать деталей для четырёх вариантов пассажиров, двери, дизеля и оборудования архива создаёт `evacuation.py`. Ботинок, каску, дыхательный аппарат и ремни преследователя собирает `foundry.py`. В Godot `Stalker` прикрепляет их к костям `joint15` и `joint3`. Ещё шесть модулей собирает `railway.py`. В Godot отдельные оси вращения предусмотрены для стрелки прибора, колёс, рычага и тормоза дрезины. Координаты монтажа задаются в метрах. В сцене Proletarskaya объекты разнесены для просмотра. При экспорте отдельной детали верни её начало в ноль.
- Модели с костями сохраняют матрицы привязки и исходные дорожки анимаций. Для них Blender вычисляет затенение вершин и порядок треугольников, скрипт переносит результат в исходную структуру glTF. Для фигуры «Другого» в sculpt.py используй исходную сетку 5.0 из коммита 31819c5 или base-5.glb из архива Blender. Повторный запуск на изменённой сетке заблокирован. Для статических моделей выборочно применяются фаски, упрощение сетки, исправление UV и контактные тени.
- В восьми файлах импорта отключена автоматическая генерация LOD. В Godot 4.3 у этих моделей при упрощении появлялись треугольники нулевой площади. Мелкие обломки и повторяющиеся секции скрываются по расстоянию.
- Палитру части объектов, материалы OBJ, общую текстуру вагонов, свечение ламп и надписи назначает Godot. Окончательный вид проверяй в игре. В `Proletarskaya.blend` для просмотра цветов включи Material Preview.
- Исходные авторы и лицензии указаны в основном README и в папках наборов.

## Проверка после замены моделей

После просмотра изменений скопируй нужные файлы из `out/` в одноимённые папки проекта. Для Linux используй изолированный каталог данных, так как тест создаёт новую смену.

```bash
godot --headless --import
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check_transit.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check_channel.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check_regressions.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check_signal.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check_work.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check_voices.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check_curtain.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check_escape.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check_choices.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 30 --script tools/art/check_staging.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless -- --smoke
```

При успехе выводятся `ART OK`, `TRANSIT OK`, `CHANNEL OK`, `REGRESSIONS OK`, `SIGNAL OK`, `WORK OK`, `VOICES OK`, `CURTAIN OK`, `ESCAPE OK`, `CHOICES OK`, `STAGING OK` и `SMOKE OK`. Первая проверка измеряет отступы обломков от оси текущей сети, проверяет дежурку и индикаторы пульта, проводит игрока по платформе и проверяет наведение на дизель, ключ и первую записку. Повторный запуск проверяет новую планировку. Вторая проверка переключает камеры и свет, вызывает поезд, проводит игрока через турникеты, в вагон и обратно, проверяет сброс и автоматическое прибытие в пятую смену. Третья проверяет взаимодействия во всех девяти локациях, осмотр предметов, повторный вход с сохранения, три развязки и сохранность файла основной игры. Четвёртая проверяет запись ритма, оплату, паузу, воздух, кабель, карту и ключи. Пятая проверяет стрелку и расход заряда, сигнал опасности, тишину, движение рук и экстренный тормоз. Шестая проверяет восстановление работы после провала смены и перезапуска. Седьмая проверяет русскую и английскую озвучку каждой реплики в сценарии. Восьмая проверяет взаимодействия через E в прологе и четырёх финалах. Девятая моделирует переводы без подработок, проходит решётку, проверяет погоню, отключение штекера через E и звонок в шестую смену. Десятая проверяет сдачу смены через журнал, слив на платформе и загрузку этих решений с диска. Одиннадцатая считает вспышки у двери при выключенных звуке и интерфейсе. Последняя проходит основные смены и развязки.
