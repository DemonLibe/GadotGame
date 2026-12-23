# «Сигнал» · музыка и эффекты Hope Light

Дорожки уже лежат в `sounds/shift`. Для их пересборки нужны Python 3, NumPy, SciPy и FFmpeg с libvorbis. Для демонстрационного MP3 нужен и libmp3lame.

Из корня проекта выполни

```sh
python3 tools/audio/shift.py --listen /tmp/HopeLight-Signal.mp3
godot --headless --import
```

Команда перезапишет 27 файлов Ogg Vorbis. Без параметра `--listen` создаются только игровые файлы. Сохрани файлы `.ogg.import` со всеми параметрами зацикливания.

В `scripts/shift_score.gd` три партии по 16 тактов при 80 ударах в минуту идут от общего начала. В игре `window`, `depth` и `pursuit` плавно меняют громкость на шине Music. Демонстрационная аранжировка сводит их в один 48-секундный фрагмент. Речь и прослушивание прибора приглушают музыку. Эффекты дрезины, шагов, прибора и существа воспроизводятся отдельно.

## «Смена 08» · версия 3.9 и выше

`python3 tools/audio/night.py --album /tmp/HopeLight` создаёт девять тем и MP3-альбом. В игре `night0` звучит в меню (144 секунды), а `night1`–`night8` в игровых сменах (по 96 секунд). У каждой темы свой рисунок мелодии и инструментов. Пульс и низкий фон замыкаются через 48 секунд на той же сетке. Параметр loop в файлах импорта должен быть включён.

Озвучка английских реплик требует Python 3, piper-tts, FFmpeg и модели en_US-libritts_r-medium вместе с одноимённым файлом .onnx.json. Выполни `python3 tools/voice/english.py /path/to/en_US-libritts_r-medium.onnx`, затем `godot --headless --import`. Английский текст берётся из locale/en.po. Для оригинала используй tools/voice/generate.py.
