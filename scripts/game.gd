extends Node
## Глобальное состояние (автозагрузка Game): день, поручения, страх, реплики и звук.

signal tasks_changed

# Только закрытые поручения. Частично выполненные устройства создаются заново.
const SAVABLE := ["generator", "engine_echo", "knock", "crank", "filters", "webs", "sensor", "inspect:end",
	"inspect:cart", "descend", "platform", "door", "water", "token", "fuse", "cable",
	"valves", "cartpush", "relay", "photo"]
var completed: Array[String] = []
var checkpoint_day := 0
var lift_floor := 0
signal message(text: String, color: Color, duration: float)
signal end_day_requested
## Герой сделал запись в дневнике.
signal diary_written(text: String, foreign: bool)
## Шум: существа слышат его в радиусе radius.
signal noise_made(pos: Vector3, radius: float)
## Собраны все записки и выбрана тайная концовка (запереть решётку изнутри).
signal seal_requested

const FINAL_DAY := 5
## Кто поднялся в пятую смену, не докладывая, спускается ещё дважды: шестая — звонок домой, седьмая — выбор.
const LAST_DAY := 7
const GEAR_AMMO_BOXES := 4
## Смены, в которые пролом в старую линию открыт (в остальные он заложен кирпичом).
const OLD_LINE_DAYS := [3, 4, 5, 6]
## Пул поручений: вид → с какой смены. Сколько поручений из пула добавить в смену (сверх сюжетных).
const POOL := {"filters": 1, "webs": 1, "cable": 2, "fuse": 2, "valves": 2, "cartpush": 2, "photo": 2, "relay": 3}
const POOL_PER_DAY := [0, 0, 1, 1, 0, 0]
const THOUGHT := Color(0.93, 0.91, 0.84)
const WHISPER := Color(0.62, 0.64, 0.75)
const SYSTEM := Color(0.6, 0.86, 0.6)
const CHANNEL_PATH := "user://channel_05.cfg"
const EPISODE_FILE := "user://archive_room.cfg"
var resume_archive := false
var tape_found := false
var opened_reels: Array[int] = []
var lost_shifts := 0
const SAVE_PATH := "user://hope_light.cfg"

# Два интервала между тремя ударами. Старые сохранения получают ритм по умолчанию.
const DEFAULT_KNOCK := Vector2(0.32, 0.78)
var filed_by_hand := false
var line_cut := false
var outcome := ""
var home_signal := false
var knock := DEFAULT_KNOCK
var answered_door := false
var took_sheet := false
var path_marks := 0  # По одному биту на смену. Синие следы отца на листе Маши.
var day := 1
var tasks: Array[Dictionary] = []
var fear := 0.0
var ended := false
var notes_read := {}  # прочитанные записки (id → true), копятся за всю игру
var pending_day := 1  # с какой смены начать, когда загрузится сцена игры
var valve_order: Array = [1, 2, 3]  # в каком порядке перекрывать задвижки сегодня
## Чему «Другой» научился у обходчика: сколько раз тот пересидел в шкафу и сколько раз прогнал светом.
var habit := {"hide": 0, "light": 0}
var gear := {}  # что собрано в шестую смену и взято в седьмую: pistol, ammo, batteries
const NOTES_TOTAL := 9
var _said := {}
var diary: Array = []          # записи героя за прохождение
var shift_seconds := 0.0
var active_run := false
var network_seed := 0
var extra_task := ""
var _task_day := 0


var _voice_levels := {}


func _ready() -> void:
	var levels = JSON.parse_string(FileAccess.get_file_as_string("res://voice/levels.json"))
	if levels is Dictionary:
		_voice_levels = levels
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	var tape := SaveStore.read_config(CHANNEL_PATH, _valid_tape)
	if tape:
		tape_found = bool(tape.get_value("archive","found",false))
		lost_shifts = maxi(0,int(tape.get_value("archive","losses",0)))
		var viewed = tape.get_value("archive","reels",[])
		if viewed is Array:
			for id in [2,8]:
				if id in viewed:
					opened_reels.append(id)


func _valid_tape(cfg: ConfigFile) -> bool:
	return cfg.get_value("archive","found",-1) is bool and cfg.get_value("archive","losses",0) is int


func has_recorded_knock() -> bool:
	# На старых профилях ключ обязательно пройден до второй смены.
	return home_signal or completed.has("knock") or _task_day > 1 or not outcome.is_empty() or not knock.is_equal_approx(DEFAULT_KNOCK)


func _valid_episode(cfg: ConfigFile) -> bool:
	var entry = cfg.get_value("archive","entry",false)
	if not entry is Dictionary:
		return false
	# Пустая запись после финала и начальное депо не открывают «Продолжить».
	if entry.is_empty():
		return true
	return entry.get("place") is int and entry.place >= 0 and entry.place <= 9 \
		and entry.get("battery") is float and is_finite(entry.battery) and entry.get("cells") is int


func read_episode() -> Dictionary:
	var file := SaveStore.read_config(EPISODE_FILE, _valid_episode)
	if not file:
		return {}
	var entry: Dictionary = file.get_value("archive","entry")
	return entry if entry.get("place",0) > 0 else {}


func write_episode(entry: Dictionary) -> void:
	var file := ConfigFile.new()
	file.set_value("archive", "entry", entry)
	SaveStore.write_config(EPISODE_FILE, file, entry.get("place",0) > 0)


## Запись камеры живёт отдельно от текущей смены, в том числе при повторном просмотре.
func trace_channel(loss := false) -> void:
	if tape_found and not loss:
		return
	tape_found = tape_found or not loss
	lost_shifts += int(loss)
	_save_channel()


func reveal_reel(id: int) -> void:
	if id not in [2,8] or id in opened_reels:
		return
	opened_reels.append(id)
	_save_channel()


func _save_channel() -> void:
	var tape := ConfigFile.new()
	tape.set_value("archive","found",tape_found)
	tape.set_value("archive","losses",lost_shifts)
	tape.set_value("archive","reels",opened_reels)
	SaveStore.write_config(CHANNEL_PATH,tape)


# --- Поручения -------------------------------------------------------------

func build_tasks(d: int) -> void:
	var recent: Array = []
	if _task_day == d - 1:
		for task in tasks:
			if task.done and POOL.has(task.kind):
				recent.append(task.kind)
	if _task_day != d:
		_task_day = d
		extra_task = ""
		valve_order = [1, 2, 3]
	tasks.clear()
	_said.clear()
	match d:
		6:
			_task("phone", tr("Снять трубку у стола"), 1)
			_task("threshold", tr("Проверить дверь под табличкой «Выход»"), 1)
			_task("return", tr("Оставить Маше записку в журнале"), 1)
			tasks_changed.emit()
			return
		7:
			_task("exit", tr("Дойти за решётку. Найти дверь № 48 или поезд"), 1)
			tasks_changed.emit()
			return
	if d != 4:
		_task("radio", tr("Забрать рацию со стола"), 1)
	if d == 3:
		_task("engine_echo", tr("Заглушить дизель и послушать, что стучит внутри"), 1, true)
	elif d == FINAL_DAY:
		_task("generator", tr("Подать питание на свет и вентиляцию"), 1, true)
	else:
		_task("generator", tr("Запустить генератор на станции"), 1)
	# Сюжетные поручения смены — всегда.
	var taken: Array = []
	match d:
		1:
			_task("knock", tr("Проверить связь у входа в тоннель"), 3)
			_task("crank", tr("Проверить динамо фонаря (держать R две секунды)"), 1, true)
			_task("filters", tr("Сменить фильтр В-1 на станции, у генератора"), 1, true)
			_task("webs", tr("Сжечь паутину в тоннеле"), 2, true)
			taken = ["filters", "webs"]
		2:
			_task("sensor", tr("Перезагрузить датчик движения на 3-м пикете"), 1)
			_task("inspect:end", tr("Осмотреть следы у жёлтого ограждения слева за ПК 6"), 1)
		3:
			_task("inspect:cart", tr("Проверить вагонетку"), 1)
			_task("descend", tr("Пройти в старую линию (пролом в правой стене тоннеля у ПК %d)") % Level.BREACH_PK, 1)
			_task("platform", tr("Найти старую платформу «Пролетарская»"), 1)
			_task("door", tr("Прислушаться у двери на старой платформе"), 1)
			taken = ["cartpush"]  # вагонетку сегодня укатил кто-то другой
		4:
			_task("water", tr("Откачать воду в третьей штольне"), 1)
			_task("token", tr("Найти жетон Седьмого в старой линии"), 1)
			_pool_task("fuse", d)  # «во второй штольне выбивает щиток» — так сказал диспетчер
			taken = ["fuse"]
		_:
			_task("inspect:grate", tr("Проверить решётку в конце тоннеля"), 1)
	# Остальное — из пула, каждый раз своё и в других местах.
	var pool: Array = []
	for kind in POOL:
		if d >= int(POOL[kind]) and not taken.has(kind):
			pool.append(kind)
	if POOL_PER_DAY[d] > 0 and not pool.is_empty():
		# Вылет или повтор не меняют поручение, за которое уже могли заплатить.
		if not pool.has(extra_task):
			# В четвёртую смену обязательно чинить щиток. Не ставим его дважды подряд.
			var fresh := pool.filter(func(key): return not recent.has(key) and not (d == 3 and key == "fuse"))
			extra_task = (fresh if not fresh.is_empty() else pool).pick_random()
			valve_order.shuffle()
		_pool_task(extra_task, d)
	if d != FINAL_DAY:
		_task("return", tr("Сдать смену по рации или в журнале") if d == 2 else tr("Доложить диспетчеру по рации"), 1)
	tasks_changed.emit()


## Поручение из пула. Цели растут со сменой; порядок задвижек — каждый раз новый.
func _pool_task(kind: String, d: int) -> void:
	match kind:
		"filters":
			_task("filters", tr("Заменить забитые фильтры"), d)
		"webs":
			_task("webs", tr("Сжечь паутину в тоннеле"), mini(d + 1, 5))
		"cable":
			_task("cable", tr("Заглушить дизель и заизолировать кабель в тоннеле"), 1)
		"fuse":
			_task("fuse", tr("Заменить предохранитель в щитке (запасной — в служебной комнате)"), 1)
		"valves":
			_task("valves", tr("Перекрыть задвижки строго по порядку: З-%d → З-%d → З-%d") % valve_order, 3)
		"cartpush":
			_task("cartpush", tr("Докатить вагонетку до ПК 2 (толкать, удерживая E)"), 1)
		"relay":
			_task("relay", tr("Повесить ретрансляторы рации (ящик — на станции)"), 3)
		"photo":
			_task("photo", tr("Сфотографировать точки осмотра (помечены мелом)"), 3)


## Начать поручение заново (перепутал задвижки — пар сорвал всё, что перекрыл).
func reset_task(kind: String) -> void:
	for t in tasks:
		if t["kind"] == kind and not t["done"]:
			t["progress"] = 0
	tasks_changed.emit()


func _task(kind: String, text: String, target: int, optional := false) -> void:
	tasks.append({"optional": optional, "kind": kind, "text": text, "target": target, "progress": 0, "done": false})


## Добавляет поручение перед финальным «отметиться в журнале».
func add_task(kind: String, text: String, target: int) -> void:
	var t := {"kind": kind, "text": text, "target": target, "progress": 0, "done": false}
	tasks.insert(maxi(tasks.size() - 1, 0), t)
	tasks_changed.emit()


func report(kind: String, amount := 1) -> void:
	var changed := false
	var closed := false
	for t in tasks:
		if t["kind"] == kind and not t["done"]:
			t["progress"] = mini(int(t["progress"]) + amount, int(t["target"]))
			if t["progress"] >= t["target"]:
				t["done"] = true
				closed = true
				if kind not in ["return", "knock", "door", "phone", "threshold", "exit"]:
					say(tr("Выполнено: ") + str(t["text"]), SYSTEM, 3.0)
				Meta.pay_once(kind, Meta.task_pay(kind), tr("поручение"))
			changed = true
	if closed and active_run and day <= FINAL_DAY and kind in SAVABLE:
		if checkpoint_day != day:
			completed.clear()
		checkpoint_day = day
		if not completed.has(kind):
			completed.append(kind)
		save_day(day)
	if changed:
		tasks_changed.emit()


func restore_work(d: int, resume: bool) -> bool:
	if not resume or checkpoint_day != d or d > FINAL_DAY:
		completed.clear()
		checkpoint_day = 0
		return false
	# Старая контрольная точка после запуска дизеля остаётся под землёй.
	var restored := d == 3 and "generator" in completed
	for task in tasks:
		if task.kind in completed:
			task.progress = task.target
			task.done = true
			restored = true
	if restored:
		tasks_changed.emit()
	return restored


func tasks_progress(kind: String) -> int:
	for t in tasks:
		if t["kind"] == kind:
			return int(t["progress"])
	return 0


func task_target(kind: String) -> int:
	for t in tasks:
		if t["kind"] == kind:
			return int(t["target"])
	return 0


func has_open_task(kind: String) -> bool:
	for t in tasks:
		if t["kind"] == kind and not t["done"]:
			return true
	return false


## Первое невыполненное поручение (для подсказки по рации).
func first_open_task() -> String:
	for t in tasks:
		if not t.get("optional", false) and t["kind"] not in ["return", "radio"] and not t["done"]:
			return str(t["kind"])
	return ""


## Сколько записок прежних обходчиков прочитано (письмо дочери не в счёт).
func notes_count() -> int:
	var n := 0
	for k in notes_read:
		if str(k).begins_with("n"):
			n += 1
	return n


## Всё, кроме «отметиться в журнале», выполнено.
func all_done() -> bool:
	for t in tasks:
		if not t.get("optional", false) and t["kind"] != "return" and not t["done"]:
			return false
	return true


func remaining_text() -> String:
	var parts: PackedStringArray = []
	for t in tasks:
		if not t.get("optional", false) and t["kind"] != "return" and not t["done"]:
			parts.append(str(t["text"]).to_lower())
	return ", ".join(parts)


# --- Сохранение (какая смена следующая) ----------------------------------------

func reset_story() -> void:
	lift_floor = 0
	completed.clear()
	checkpoint_day = 0
	active_run = false
	network_seed = 0
	_task_day = 0
	extra_task = ""
	habit = {"hide": 0, "light": 0}
	diary.clear()
	gear.clear()
	knock = DEFAULT_KNOCK
	line_cut = false
	filed_by_hand = false
	outcome = ""
	home_signal = false
	answered_door = false
	took_sheet = false
	path_marks = 0


func save_day(d: int, active := true) -> void:
	active_run = active
	if not active or d != LAST_DAY:
		lift_floor = 0
	var cf := ConfigFile.new()
	cf.set_value("progress", "active", active)
	cf.set_value("progress", "completed", completed if active and checkpoint_day == d else [])
	cf.set_value("progress", "network", network_seed)
	cf.set_value("progress", "lift", lift_floor)
	cf.set_value("progress", "task", extra_task if _task_day == d else "")
	cf.set_value("progress", "valves", valve_order)
	cf.set_value("progress", "habit", habit)
	cf.set_value("progress", "diary", diary.slice(maxi(0, diary.size() - 40)))
	cf.set_value("progress", "day", d)
	cf.set_value("progress", "notes", notes_read.keys())
	cf.set_value("progress", "gear", gear)
	cf.set_value("progress", "knock", knock)
	cf.set_value("progress", "home_signal", home_signal)
	cf.set_value("progress", "outcome", outcome)
	cf.set_value("progress", "filed_by_hand", filed_by_hand)
	cf.set_value("progress", "line_cut", line_cut)
	cf.set_value("progress", "answered_door", answered_door)
	cf.set_value("progress", "took_sheet", took_sheet)
	cf.set_value("progress", "path_marks", path_marks)
	SaveStore.write_config(SAVE_PATH, cf, active)


func _valid_progress(cf: ConfigFile) -> bool:
	var shift = cf.get_value("progress","day",0)
	if not shift is int or shift < 1 or shift > LAST_DAY:
		return false
	for key in ["completed","notes","diary","valves"]:
		if not cf.get_value("progress",key,[]) is Array:
			return false
	if not cf.get_value("progress","network",0) is int:
		return false
	var learned = cf.get_value("progress","habit",{})
	var items = cf.get_value("progress","gear",{})
	return learned is Dictionary and items is Dictionary \
		and learned.get("hide",0) is int and learned.get("light",0) is int \
		and items.get("ammo",0) is int and items.get("batteries",0) is int


func load_day() -> int:
	lift_floor = 0
	completed.clear()
	checkpoint_day = 0
	var cf := SaveStore.read_config(SAVE_PATH, _valid_progress)
	if not cf:
		active_run = false
		return 1
	var d := clampi(int(cf.get_value("progress", "day", 1)), 1, LAST_DAY)
	active_run = bool(cf.get_value("progress", "active", d > 1))
	if active_run and d == LAST_DAY:
		var floor_id = cf.get_value("progress","lift",0)
		if floor_id is int and floor_id >= 1 and floor_id <= 4:
			lift_floor = floor_id
	var saved = cf.get_value("progress", "completed", [])
	if active_run and saved is Array and d <= FINAL_DAY:
		checkpoint_day = d
		for k in SAVABLE:
			if saved.has(k):
				completed.append(k)
	network_seed = int(cf.get_value("progress", "network", 0))
	_task_day = d
	extra_task = str(cf.get_value("progress", "task", ""))
	var valves = cf.get_value("progress", "valves", [])
	valve_order = valves if valves is Array and valves.size() == 3 and valves.has(1) and valves.has(2) and valves.has(3) else [1, 2, 3]
	var learned = cf.get_value("progress", "habit", {})
	for key in ["hide", "light"]:
		habit[key] = maxi(0, int(learned.get(key, 0))) if learned is Dictionary else 0
	diary.clear()
	var entries = cf.get_value("progress", "diary", [])
	if entries is Array:
		for entry in entries:
			if entry is Array and entry.size() == 4 and entry[0] is int \
					and entry[1] is String and entry[2] is String and entry[3] is bool:
				diary.append(entry)
	var notes = cf.get_value("progress", "notes", [])
	if notes is Array:
		for k in notes:
			notes_read[str(k)] = true
	var items = cf.get_value("progress", "gear", {})
	gear = items if items is Dictionary else {}
	line_cut = bool(cf.get_value("progress", "line_cut", false))
	filed_by_hand = bool(cf.get_value("progress", "filed_by_hand", false))
	outcome = str(cf.get_value("progress", "outcome", ""))
	home_signal = bool(cf.get_value("progress", "home_signal", false))
	var rhythm = cf.get_value("progress", "knock", DEFAULT_KNOCK)
	knock = DEFAULT_KNOCK
	if rhythm is Vector2 and rhythm.is_finite():
		knock = rhythm.clamp(Vector2.ONE * 0.16, Vector2.ONE * 1.8)
	answered_door = bool(cf.get_value("progress", "answered_door", false))
	took_sheet = cf.get_value("progress", "took_sheet", false) == true
	var steps = cf.get_value("progress", "path_marks", 0)
	path_marks = steps if steps is int and steps >= 0 and steps < 128 else 0
	return d


# --- Реплики и страх -------------------------------------------------------

## Реплика. Мысли героя (THOUGHT) не звучат субтитрами — он записывает их в дневник (J).
## Диспетчер, шёпот, голоса и подсказки — субтитрами, как раньше.
func say(text: String, color := THOUGHT, duration := 4.0) -> void:
	text = tr(text)
	if color == THOUGHT:
		write_diary(text)
		return
	# «Погружение»: подсказок на экране нет — они уходят в дневник, как всё остальное.
	if color == SYSTEM:
		text = KeyLayout.hint(text)
	if color == SYSTEM and Settings.get_value("immersive"):
		write_diary(text)
		return
	message.emit(text, color, duration)


## Запись в дневнике: [смена, время смены «ЧЧ:ММ», текст, чужая ли рука].
func write_diary(text: String) -> void:
	if not diary.is_empty() and diary[-1][0] == day and str(diary[-1][2]) == text:
		return
	diary.append([day, shift_clock(), text, false])
	diary_written.emit(text, false)


## Запись не его рукой: появляется в дневнике сама.
func write_foreign(text: String) -> void:
	text = tr(text)
	diary.append([day, shift_clock(), text, true])
	diary_written.emit(text, true)


## Часы смены: заступил в 23:00, одна секунда игры — десять секунд ночи.
func shift_clock() -> String:
	var mins := 23 * 60 + int(shift_seconds / 6.0)
	return "%02d:%02d" % [(mins / 60) % 24, mins % 60]


## Реплика, которая звучит не больше одного раза за день.
func say_once(key: String, text: String, color := THOUGHT, duration := 4.0) -> void:
	if _said.has(key):
		return
	_said[key] = true
	say(text, color, duration)


func make_noise(pos: Vector3, radius: float) -> void:
	noise_made.emit(pos, radius)


func add_fear(amount: float) -> void:
	fear = clampf(fear + amount, 0.0, Achievements.fear_max())


# --- Звук ------------------------------------------------------------------

func voice_path(id: String) -> String:
	var localized := "res://voice/en/%s.ogg" % id
	if Settings.get_value("language") == "en" and ResourceLoader.exists(localized):
		return localized
	return "res://voice/%s.ogg" % id


## Поправка до панорамы и расстояния. Ключ соответствует фактически выбранному файлу.
func voice_gain(path: String) -> float:
	return float(_voice_levels.get(path.trim_prefix("res://voice/"), 0.0))


func prepare_voice(source, id: String) -> void:
	var path := voice_path(id)
	source.stream = load(path) as AudioStream
	source.volume_db = voice_gain(path)
	if not source.is_in_group("story_voice"):
		source.add_to_group("story_voice")


func play_at(stream: AudioStream, pos: Vector3, volume_db := 0.0) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.unit_size = 8.0
	scene.add_child(p)
	p.global_position = pos
	p.bus = Settings.spatial_bus(p)
	p.finished.connect(p.queue_free)
	p.play()


func play_ui(stream: AudioStream, volume_db := 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db - 2.5
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


# --- Управление ------------------------------------------------------------
# Физические клавиши: работают и на русской раскладке.

func _setup_input() -> void:
	for n in range(1,9):
		_bind("slot_%d" % n, [KEY_1+n-1])
	if not InputMap.has_action("burn"):
		InputMap.add_action("burn")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("burn", mb)


func _bind(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
