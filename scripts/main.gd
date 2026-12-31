class_name Main
extends Node3D
## Точка входа Hope Light: собирает мир, показывает меню, раскладывает объекты
## на каждую смену, управляет паузой, провалом смены и финалом.

const SPAWN := Vector3(Level.SHAFT_X + 1.6, Level.ROOM_Y + 0.1, Level.SHAFT_Z + 2.4)
const SPAWN_YAW := 0.588  # atan2(1.6, 2.4) — лицом к люку
## После провала смена начинается заново уже внизу — у подножия лестницы, лицом к тоннелю.
const BOTTOM_SPAWN := Vector3(Level.SHAFT_X + 0.5, Level.FLOOR_Y + 0.05, Level.SHAFT_Z - 2.0)
const START_BATTERY := 50.0
const MENU_SCENE := "res://scenes/main_menu.tscn"

# Места в тоннелях. tunnel: -2 — станция (стена x = -3), -1 — основной тоннель (along = z),
# 0.. — штольни (along = метры от развилки). side: -1 / +1 — стена.
# Сеть тоннелей каждую смену своя — места раскладываются по ней заново (_make_spots); первые — на станции.
# Вентблоки: [tunnel, side, along, имя]
var VENT_SPOTS: Array = []
# Ящики: [tunnel, along, смещение поперёк]
var CRATE_SPOTS: Array = []
# Места для большой паутины поперёк прохода: [tunnel, along], от станции вглубь.
var WEB_SPOTS: Array = []
const WEBS_PER_DAY := [0, 2, 4, 5, 7, 9, 3, 6]
# Шкафы-укрытия: [tunnel, side, along]. tunnel -2 — станция.
var HIDEOUT_SPOTS: Array = []
## Генератор: сколько топлива в баке в начале смены (канистры раскладываются по бюджету смены).
const GEN_FUEL := [0.0, 100.0, 70.0, 60.0, 50.0, 50.0, 100.0, 0.0]
## Затопленная штольня (четвёртая смена): номер штольни и участок воды.
const FLOOD_BRANCH := 2
const FLOOD_FROM := 18.0
# Места на стенах для поручений из пула (щиток, задвижки, ретрансляторы, точки осмотра): [tunnel, side, along].
var WALL_TASK_SPOTS: Array = []
## Щиток четвёртой смены — во второй штольне (о нём говорит диспетчер).
var FUSE_DAY4: Array = [1, 1, 40.0]
const RELAY_BOX := Vector3(-2.2, Level.FLOOR_Y, -38.5)
# Где искрит кабель на третьей смене: [side, z].
var CABLE_SPOTS: Array = []
const LETTER := ["Письмо от Маши", "Пап, я не спала. Слышала, как ты уходил.\n\nЗвонок не починили. Ты стучи как всегда, три раза. Я один раз изнутри. Только не сразу открывай, дай мне до двери дойти. Я пока медленно.\n\nА когда мне сделают операцию, давай наперегонки от лифта. Я тебе дам фору.\n\nМаша\n\nP.S. Фонарик на обороте. Это тебе."]

# Надписи мелом: [tunnel, side, along, высота над полом, текст]. tunnel -3 — стена шахты (along = y).
# Копятся день за днём.
const NOTES := {
	2: [[-1, -1, -122.0, 1.7, "НЕ ОСТАВАЙСЯ\nБЕЗ СВЕТА"]],
	3: [[-1, 1, -200.0, 1.7, "ЕСЛИ СЛЫШИШЬ ДОМ\nОТОЙДИ ОТ ДВЕРИ"],
		[-1, -1, -65.0, 1.4, "|||| |||| |||| ||"]],
	4: [[-1, -1, -101.0, 1.7, "ОН СЧИТАЕТ\nТВОИ ШАГИ"],
		[0, 1, 56.0, 1.7, "ЧЕТВЁРТЫЙ\nОТКРЫВАЕТ"],
		[-3, 0, 4.0, 0.0, "НЕ СМОТРИ ВНИЗ"]],
	5: [[-1, -1, -318.5, 1.8, "ТВОЯ СМЕНА"],
		[-1, 1, -117.5, 1.7, "ОН УЖЕ ЗДЕСЬ"]],
	6: [[-1, -1, -58.0, 1.7, "ВОСЬМОЙ ВЕРНУЛСЯ"]],
	7: [[-1, 1, -368.0, 1.7, "ПОЕЗД ЖДЁТ"], [-1, -1, -330.0, 1.5, "→ → →"]],
}

## Карта растёт: докуда по основному тоннелю открыто в каждую смену (z ограждения по старой схеме —
## переводится в нынешнюю сеть). Штольни открыты со второй смены, если их развилка не за ограждением.
const OLD_DAY_LIMIT_Z := [0.0, -117.5, -197.0, -239.0, -321.5, -1000.0, -321.5, -1000.0]
const BRANCH_OPEN_FROM := 2
var DAY_LIMIT_Z: Array = OLD_DAY_LIMIT_Z.duplicate()
## Сложность растёт: существа, коробки патронов, патроны в оружейном ящике.
const CREATURES_PER_DAY := [0, 0, 0, 2, 4, 6, 0, 4]
const AMMO_BOXES_PER_DAY := [0, 0, 0, 3, 3, 4, Game.GEAR_AMMO_BOXES - 2, 4]  # в шестую — ещё две в старой линии
const PISTOL_ROUNDS := [0, 0, 0, 6, 4, 6, 6, 0]
## Седьмая смена: кусачие пауки на полу с самого начала; вагон метро за проломом (центр головного вагона).
const BITERS_AT_START := 8
## Старая линия по сменам: сколько клеток прорастёт, сколько в ней существ и находок.
const LOWER_CELLS := {3: 240, 4: 320, 5: 384, 6: 430}
## На длинном пути к двери при тихом шаге уходит почти весь заряд.
const LONG_PLATFORM_WALK := 210.0
const LOWER_CRAWLERS := {3: 3, 4: 5, 5: 7, 6: 3}
const LOWER_RELICS := {3: 8, 4: 10, 5: 12, 6: 10}
## Служебки за решёткой: [наверняка, ещё одна с вероятностью]. Ключ от каждой — у останков где-то в линии.
const STOREROOMS := {3: [1, 0.5], 4: [2, 0.5], 5: [3, 0.0], 6: [4, 0.0]}
const LOWER_LISTENERS := {3: 3, 4: 3, 5: 5, 6: 5}
## Старые шкафы внизу — с пятой смены, когда туда спускается «Другой».
const LOWER_HIDEOUTS := {3: 4, 4: 6, 5: 12, 6: 12}
## Находки: [название, цена]; чем дальше от лестницы, тем дороже.
const RELICS := [["серебряные монеты", 60], ["подстаканник", 50], ["карманные часы", 90], ["путейский фонарь", 70], ["эмалированная табличка", 80]]
## Мелом на кирпиче — по смене. Старая линия помнит тех, кто был здесь раньше.
const LOWER_CHALK := {
	3: ["ЗДЕСЬ ОН НЕ СЧИТАЕТ", "1913 — 1917 — 19??"],
	4: ["СЕДЬМОЙ ОТВЕТИЛ", "ЛИНИЯ КАЖДУЮ НОЧЬ ДРУГАЯ", "НЕ ИДИ НА ГОЛОС"],
	5: ["ВОСЬМОЙ, ТЫ ОПОЗДАЛ", "СЛЕДУЮЩАЯ — КУХНЯ"],
	6: ["ТЫ УЖЕ ВЫБРАЛСЯ?", "ОН ЖДЁТ НАВЕРХУ"],
}
## Коробки с болтами по тоннелю — каждую смену (столько на старую схему; в нынешней — по размеру сети).
const BOLT_BOXES := 4
const CART_DAY3_Z := -155.0
const SENSOR_Z := Level.TUN_Z0 - Level.PICKET_STEP * 3.0 + 1.5
const DOUBLE_Z := SENSOR_Z - 11.5
var METRO_CAR_Z := -390.0

## Комнаты, открытые в каждую смену: [сюжетная комната (0–2 — у тоннеля, 3–5 — в конце первых штолен), записка].
const ROOM_SCHEDULE := {
	1: [[0, "n1"]],
	2: [[3, "n2"], [1, "n3"]],
	3: [[4, "n4"], [0, "n5"]],
	4: [[5, "n6"], [2, "n7"]],
	5: [[1, "n8"]],
}
## Записки прежних обходчиков: из них складывается история тоннеля.
const NOTE_TEXTS := {
	"n1": ["Журнал бригады Гусева, 1979", "12 марта. Врезались в старый перегон. Кирпич клеймёный, 1913 год. За кладкой горит лампочка. Лампочку вывернул Петров. В рукавице принёс, горячая.\n\n13 марта. Связист велел проверить ключ. Три удара в нашу сторону, с той стороны один. Так мы узнали, что за стеной остались люди.\n\n14 марта. Пробили. За стеной пусто. На полу у стены с той стороны — следы от колен.\n\n15 марта. Петров принёс вторую лампочку."],
	"n2": ["Наряд на ремонт. Дом 12", "Кв. 48. Заявка повторная. При нажатии кнопки вызова в подъезде слышна работа дизельного двигателя.\n\nВыполнено. Снял кнопку, концы изолировал. Из квартиры попросили подождать, пока девочка дойдёт до двери. Ждал 18 минут.\n\nКвартира после пожара пустует с июня.\n\nРасход — 16 см изоленты."],
	"n3": ["Кассета 8. Сторона Б", "03:39:54   Звон ключей.\n03:39:57   Обходчик просит жену отойти от двери.\n03:40:00   Обходчик просит жену отойти от двери.\n03:40:03   Женщина спрашивает, которого из них слушать.\n\nПримечание при расшифровке. Вторую фразу слышно раньше, если пустить ленту в другом магнитофоне. Проверяли втроём."],
	"n4": ["Выкройка на обороте схемы", "Бумагу сложить пополам. Уголки к середине, низ завернуть. Раздвинуть пальцами.\n\nПолучится кораблик. Пока папа на работе, пускай его в ванне. Если утонет — ничего, я сделаю ещё.\n\nНиже тем же карандашом, с нажимом.\n\nПАПА ТЫ ЕГО УЖЕ ДЕЛАЛ"],
	"n5": ["Из кармана форменной куртки", "Перед уходом я всегда проверяю газ. Вчера дошёл до остановки и вспомнил, что не проверил. Вернулся.\n\nНа кухне я стоял ко мне спиной и дёргал ручки на плите. За каждую два раза. Я тоже по два.\n\nЯ тихо закрыл дверь и поехал на работу. Первый раз за месяц в автобусе уснул."],
	"n6": ["Седьмой. Для сменщика", "Если подойдёшь к старой платформе, увидишь свою дверь. У каждого своя. У меня была обита коричневым дерматином, дырка от санок внизу.\n\nЗа ней голос сына. Я ему ответил. Ночью жена позвонила на станцию и попросила меня больше не приходить.\n\nГоворит, я бужу мальчика каждые десять минут. Проверяю, дышит ли."],
	"n7": ["Акт об отключении связи, 2001", "Стойка диспетчера демонтирована. Концы кабеля извлечены из шахты. Дежурный персонал переведён.\n\nАппарат на стене оставить. Отсутствие подключения не препятствует входящим вызовам.\n\nКарандашом на полях. С каждой смены он берёт по слову. «Приём». «Принял». «Идём». Ему осталось узнать, куда."],
	"n8": ["Седьмой. Под обложкой", "У решётки он будет просить тебя назвать место. Скажешь — первым к лестнице доберётся он. Молчи.\n\nЕсли хочешь закрыть перегон совсем, собери все девять листков. На оборотах части чертежа. Совместишь по рваным краям — увидишь, где на правой стене за решёткой второй засов.\n\nОн запирается только с той стороны. Останешься там."],
	"n9": ["Тетрадный лист в клетку", "Помнишь, я в больнице заперлась в туалете? Мне было страшно. Все стучали и говорили, что не больно. А ты сел с той стороны на пол. Через щёлку были видны шнурки. Один развязанный.\n\nЯ сама вышла завязать.\n\nСначала под дверью было бело от твоего фонаря. А потом стало темно, и я разглядела твои ботинки.\n\nНа обороте — последний кусок чертежа."],
}

## Звонки на мёртвый телефон наверху: [id озвучки (голос Маши) или "", субтитр] — по одному на снятие трубки.
const PHONE_CALLS := {
	2: [["m_phone_2", "Пап, ты зачем вчера стоял во дворе? Я стучала в окно, а ты даже рукой не помахал."]],
	3: [["m_call", "Папа?.. Папа, ты где?"],
		["", "…Гудки. Этого номера нет ни в одном справочнике. Откуда она его знает?"]],
	4: [["m_phone_4", "Пап, я приложила стакан к стенке. Слышно, как ты дышишь. Ты там стоишь или лежишь?"]],
	5: [["m_phone_0", "Папа? Папа, ты где? Ты же дома... Я тебя вижу в окне. Ты стоишь во дворе и смотришь на меня."],
		["", "…В трубке кто-то дышит. Медленно. В такт моему дыханию."]],
	# Та же запись, что вчера, — слово в слово, только медленнее и ниже.
	6: [["m_phone_0", "Папа? Папа, ты где? Ты же дома... Я тебя вижу в окне. Ты стоишь во дворе и смотришь на меня.", 0.8],
		["", "На заднем плане три раза звякает ложка в стакане. Я точно знаю, сколько пройдёт до следующего звона."]],
	7: [["m_phone_7", "Папа... Ты уже три дня дома. Но это не ты. Он не разговаривает. Он только смотрит."]],
}


const DAY_SUBTITLES := ["", "Ключ 08", "Вторая подпись", "С той стороны", "Дубликат", "Назови адрес", "Лестничная площадка", "Пока ты ждёшь"]
const DAY_THOUGHTS := ["",
	"Маша попросила не звонить в дверь. Сама хочет открыть, когда я вернусь. Пять ночей за тройную ставку. Утром отнесу первый взнос за операцию.",
	"Всю ночь она ждала меня у окна. Сегодня я взял запасные ключи. В журнале уже торчит закладка на моей странице.",
	"На кухне две кружки с чаем. Обе с моей стороны стола. В одной плавает обрывок путевого листа.",
	"Седьмой тоже просил аванс. В его личном деле фотография мальчишки с санками. На обороте мой адрес.",
	"Жена сменила замок. Спасибо ей. Теперь он не войдёт, даже если Маша решит, что это я.",
	"С лестницы я вышел в дежурку. Открыл дверь в город и оказался у того же стола. Уже шестой раз. Сниму трубку.",
	"Дверь за решёткой выходит к нам на площадку. Дальше слышен поезд. Если машина всё ещё стоит у подъезда, мы успеем в больницу."]

var level: Level
var loose_litter := preload("res://scripts/props/loose_litter.gd").new()
var haunting := Haunting.new()
var post: DutyPost
var concourse: Concourse
var surveillance: Surveillance
var siding := preload("res://scripts/props/siding.gd").new()
var player: Player
var hud: Hud
var menu: Menu
var stalker: Stalker
var director: Director
var horror: Horror
var dread: Dread
var signal_story: SignalStory
var journal: Journal
var hatch: Hatch
var radio: RadioSet
var dispatcher: Dispatcher
var ladder: Ladder
var cart: Cart
var trolley: Trolley
var _smoke_bad := false
var vents: Array[Vent] = []
var crates: Array[FilterCrate] = []
var entry_crate: FilterCrate
var doors: Array[RoomDoor] = []
var _door_of := {}            # индекс комнаты → её дверь (у генераторных дверей нет)
var generator: Generator      # главный — на станции
var reserves: Array[Generator] = []  # резервные — в генераторных по тоннелю
var _shift_id := 0
var _retry_top := false       # после падения в шахту смена начинается заново наверху, а не внизу
var _net_seed := 0            # сеть тоннелей в эту смену (после провала — та же)
var _net_fresh := false       # сеть только что собрана при загрузке — первой смене пересобирать не нужно
var _budget := {}             # расходники и существа на смену (по размеру открытой сети)
var ambience: Ambience
var score := ShiftScore.new(Game.pending_day)
var phone: WallPhone
var pump: TaskDevice
var _reported := false
const RelayPost := preload("res://scripts/props/relay_post.gd")
var _post: RelayPost
var _ambush_time := 0.0
var _station_t := 0.0
var _call_t := 0.0
var curtain: Node3D
var busy := false
var collapsing := false
var _rumble_t := 0.0
var _rock_t := 0.0
var state := "loading"  # loading / playing / paused
var _uncaptured := 0.0
var _grace := 0.0
var _smoke := false
var _debug_log := false
var _fear_peak := 0.0  # для достижения «Холодная голова»
var _used_spots: Array = []
var _trace_z := -205.0
var _photo_reveal := -1  # на каком снимке проявится «он»
var _debug_t := 0.0
var _lower_seed := 0          # старая линия в эту смену (после провала — та же)
var _carried_ids: Array = []
var _lost := {}               # где остался вещмешок с находками: {pos, amount}
var _in_lower := false        # обходчик в старой линии (для «вошёл / вынес находки»)
var _lower_taken := {}        # что уже подобрано в старой линии в эту смену (после провала не появится снова)


func _ready() -> void:
	randomize()
	_setup_environment()
	level = Level.new()
	add_child(level)
	level.build()
	_spawn_props()
	_net_seed = Game.network_seed if Game.active_run and Game.network_seed != 0 else randi()
	_build_network(_net_seed, Game.pending_day)
	_net_fresh = true

	player = Player.new()
	add_child(player)
	# За четырьмя радиусами освещения сеть уже скрыта туманом.
	player.camera.far = 4.0 * Level.LIGHT_CULL_DISTANCE
	player.footstep.connect(func():
		if not player.climbing and not player.riding:
			loose_litter.step(player.global_position, player.velocity, player.crouching))
	player.bearing = Bearing.new()
	player.bearing.main = self
	player.camera.add_child(player.bearing)
	hud = Hud.new()
	add_child(hud)
	hud.setup_hotbar(player, not debug_flag("noicons"))
	hud.setup_map(level, player)
	concourse = Concourse.new()
	level.add_child(siding)
	level.add_child(concourse)
	concourse.setup(level)
	surveillance = Surveillance.new()
	add_child(surveillance)
	surveillance.setup(self, concourse)
	hud.player = player
	player.hud = hud
	player.died.connect(func(): fail_day(tr("Тебя утащили во тьму.")))
	_debug_log = debug_flag("debug")
	if debug_flag("nomsaa"):
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if debug_flag("novig"):
		hud.hide_vignette()
	if not debug_flag("nofx"):
		Main.add_postfx(self)
	dispatcher = Dispatcher.new()
	add_child(dispatcher)
	player.dispatcher = dispatcher
	dispatcher.player = player
	dispatcher.lower = level.lower
	radio.dispatcher = dispatcher
	dispatcher.phone = phone
	phone.dispatcher = dispatcher
	dispatcher.shift_closed.connect(end_day)
	dispatcher.collapse_reported.connect(func(): _reported = true)
	Game.seal_requested.connect(_ending_seal)

	stalker = Stalker.new()
	stalker.player = player
	stalker.level = level
	stalker.cart = cart
	add_child(stalker)

	director = Director.new()
	if debug_flag("nodirector"):
		director.process_mode = Node.PROCESS_MODE_DISABLED
	director.main = self
	director.player = player
	director.stalker = stalker
	director.level = level
	add_child(director)
	horror = Horror.new()
	horror.main = self
	horror.player = player
	horror.level = level
	add_child(horror)
	dread = Dread.new()
	dread.main = self
	dread.player = player
	dread.level = level
	dread.director = director
	add_child(dread)

	ambience = Ambience.new()
	ambience.player = player
	ambience.level = level
	add_child(ambience)
	add_child(score)

	menu = Menu.new()
	add_child(menu)
	menu.resume.connect(_on_resume)
	menu.main_menu.connect(_on_main_menu)

	add_child(haunting)
	haunting.setup(self)
	Game.end_day_requested.connect(end_day)
	if OS.get_cmdline_user_args().has("--smoke"):
		_smoke = true
		_smoke_test()
	else:
		_begin(Game.pending_day)


func _exit_tree() -> void:
	ExtModels.clear_templates()


## Отладочные переключатели из адреса страницы, например …/index.html?nofx&noicons.
static func debug_flag(name: String) -> bool:
	if not OS.has_feature("web"):
		return false
	var search := str(JavaScriptBridge.eval("window.location.search", true))
	return search.contains(name)


## Облегчённый рендер (браузер). Там нет объёмного тумана, луч рисуется отдельным конусом.
static func is_web_renderer() -> bool:
	return str(ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method")) == "gl_compatibility"


## События принадлежат конкретной смене. Пауза останавливает их вместе с ней.
func after_in_shift(seconds: float, action: Callable) -> void:
	signal_story.create_tween().tween_callback(action).set_delay(seconds)


func story_quiet() -> bool:
	return (is_instance_valid(signal_story) and signal_story.is_quiet()) \
		or (is_instance_valid(dispatcher) and dispatcher.is_reporting())


func _process(delta: float) -> void:
	_grace -= delta
	if _debug_log:
		_debug_t -= delta
		if _debug_t <= 0.0:
			_debug_t = 1.0
			var cam := get_viewport().get_camera_3d()
			var lights := 0
			for l in get_tree().root.find_children("*", "Light3D", true, false):
				if (l as Light3D).is_visible_in_tree():
					lights += 1
			print("DBG lights=%d day_objects=%d draws=%d objects=%d prims=%d" % [lights, get_tree().get_nodes_in_group("day_objects").size(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			print("DBG state=%s busy=%s player=%s rot=%s cam=%s campos=%s fade=%s fps=%d" % [state, busy,
				player.global_position, player.rotation, cam.get_path() if cam else "none",
				cam.global_position if cam else Vector3.ZERO, hud.fade_alpha(), Engine.get_frames_per_second()])
	if state != "playing":
		return
	if not busy:
		Game.shift_seconds += delta
	var dialogue := dispatcher.speaking or phone._voice.playing or surveillance.active
	if not dialogue:
		for source in get_tree().get_nodes_in_group("story_voice"):
			if source.playing:
				dialogue = true
				break
	ambience.leave_space(dialogue, stalker.mode in ["hunt","pursuit"] or collapsing or story_quiet())
	score.underground(self, dialogue)
	if not busy and not collapsing:
		player.rail_shake = 0.0
		concourse.train.tick(delta, player)
		surveillance.remember(delta)
	if not busy:
		siding.tick(delta, self)
	_fear_peak = maxf(_fear_peak, Game.fear)
	if not level.lower.cells.is_empty():
		_update_lower()
	if collapsing and not busy:
		_update_collapse(delta)
	_update_water()
	if not busy:
		_update_air(delta)
	_loc_t -= delta
	if _loc_t <= 0.0:
		_loc_t = 0.4
		hud.set_location(_location_text())
	# Сервер Godot без окна не поддерживает захват мыши. Падения и остальная
	# логика смены всё равно должны обрабатываться при сквозном прогоне.
	var lost_capture := Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless"
	if curtain and not _smoke and lost_capture:
		_pause()
	if busy or _smoke:
		return
	# Сорвался в шахту.
	if not player.climbing and player.velocity.y < -16.0:
		# Прыжок в шахту — не короткая дорога вниз: очнёшься наверху, и лезть придётся заново.
		fail_day(tr("Ты сорвался в шахту."), true)
		return
	# В браузере Esc снимает захват мыши сам — тогда ставим игру на паузу.
	if lost_capture and not hud.is_shop_open():
		_uncaptured += delta
		if _uncaptured > 0.4 and _grace <= 0.0:
			_pause()
	else:
		_uncaptured = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if state == "playing" and event.is_action_pressed("ui_cancel"):
		if Game.ended:
			_on_main_menu()
		else:
			_pause()
	elif Game.ended and event.is_action_pressed("interact"):
		Game.resume_archive = not Game.read_episode().is_empty()
		get_tree().change_scene_to_file("res://scenes/archive.tscn")
	elif Game.ended and event.is_action_pressed("restart"):
		Meta.new_run()
		Game.reset_story()
		Game.save_day(1)
		Game.pending_day = 1
		get_tree().change_scene_to_file("res://scenes/before.tscn")


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.28, 0.35)
	env.ambient_light_energy = 0.04
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = not debug_flag("noglow")
	# Обычный туман работает везде, в том числе в браузере: дальний конец тоннеля тонет в черноте.
	env.fog_enabled = true
	env.fog_light_color = Color(0.015, 0.015, 0.02)
	env.fog_density = 0.022
	if not Main.is_web_renderer():
		# На ПК с Forward+ — объёмный туман, в нём виден луч фонаря.
		env.ssao_enabled = true
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.03
		env.volumetric_fog_albedo = Color(0.6, 0.6, 0.6)
		env.volumetric_fog_length = 40.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


# --- Меню и пауза ------------------------------------------------------------

func _begin(d: int) -> void:
	state = "playing"
	hud.set_ingame(not debug_flag("noingame"))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_grace = 1.5
	if debug_flag("skipstart"):
		player.input_locked = false
		busy = false
		return
	start_day(d)


func _pause() -> void:
	if state != "playing" or (busy and not curtain):
		return
	if surveillance.active:
		surveillance.close()
	state = "paused"
	if curtain:
		curtain._ui.hide()
	hud.visible = false  # меню паузы — без интерфейса и субтитров поверх
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu.show_pause()


func _on_resume() -> void:
	if curtain:
		curtain._ui.show()
	hud.visible = true
	menu.hide_all()
	get_tree().paused = false
	state = "playing"
	_grace = 1.5
	_uncaptured = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_main_menu() -> void:
	if Game.active_run and not Game.ended:
		Game.save_day(Game.day)
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


# --- Раскладка ---------------------------------------------------------------

func _mount(tunnel: int, side: int, along: float, y: float) -> Transform3D:
	if tunnel == -2:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(-3.0, y, along))
	if tunnel == -3:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(Level.SHAFT_X - Level.SHAFT_HALF + 0.02, along, Level.SHAFT_Z + 0.3))
	return level.wall_mount(tunnel, side, along, y)


func _floor(tunnel: int, along: float, lateral: float) -> Vector3:
	if tunnel == -2:
		return Vector3(-2.3, Level.FLOOR_Y, along)
	return level.floor_point(tunnel, along, lateral)


## Обстановка из набора ассетов (assets/hope_light_assets_extra): модели стоят всё время, как стены.
## Передняя сторона моделей набора — +Z.
func _spawn_kit_props() -> void:
	if not ResourceLoader.exists(ProcTex.KIT + "models/common/fuel_barrel.glb"):
		return
	var k := ProcTex.kit_model
	var ry := Level.ROOM_Y
	var x0 := Level.SHAFT_X - 3.5
	var x1 := Level.SHAFT_X + 3.5
	var z0 := Level.SHAFT_Z - 3.5
	var z1 := Level.SHAFT_Z + 3.5
	# Чайник стоит отдельно от рации и журнала.
	k.call(level, "05_service_room/small_table", Vector3(x1 - 0.43, ry, z0 + 0.49), -PI / 2)
	k.call(level, "01_duty_room/stove_kettle", Vector3(x1 - 0.43, ry + 0.725, z0 + 0.49), -PI / 2)
	k.call(level, "01_duty_room/first_aid_box", Vector3(x1 - 0.08, ry + 1.5, z0 + 0.7), -PI / 2)
	k.call(level, "common/wall_poster_schedule", Vector3(x1 - 0.02, ry + 1.5, z1 - 1.2), -PI / 2)
	k.call(level, "common/fire_extinguisher", Vector3(x0 + 0.25, ry, z0 + 2.69), PI / 2)
	# Станция: упор в конце пути, бочка и огнетушитель у генератора, щит с инструментом, плакат,
	# светофор у портала тоннеля.
	var fy := Level.FLOOR_Y
	k.call(level, "03_platform/buffer_stop", Vector3(Level.TUN_CX, fy, -30.9), PI)
	k.call(level, "common/fuel_barrel", Vector3(-2.45, fy, -47.4), 0.4)
	k.call(level, "common/fire_extinguisher", Vector3(-2.85, fy, -41.6), PI / 2)
	k.call(level, "03_platform/tool_board", Vector3(-2.97, fy + 0.9, -36.6), PI / 2)
	k.call(level, "common/wall_poster_safety", Vector3(2.98, fy + 1.5, -44.0), -PI / 2)
	_kit_light_prop("04_cast_iron_tunnel/tunnel_signal", Vector3(2.6, fy + 2.3, -49.4), 0.0)


## Обстановка сети тоннелей (пересобирается вместе с сетью): лужи, светофор у решётки, комнаты.
func _spawn_net_kit_props() -> void:
	if not ResourceLoader.exists(ProcTex.KIT + "models/common/fuel_barrel.glb"):
		return
	var fy := Level.FLOOR_Y
	var k := ProcTex.kit_model
	var z := Level.TUN_Z0 - 11.0
	while z > Level.GRATE_Z + 4.0:
		k.call(level.net, "common/puddle_decal", Vector3(Level.TUN_CX - 0.9, fy + 0.012, z), randf() * TAU)
		z -= randf_range(30.0, 60.0)
	_kit_light_prop("04_cast_iron_tunnel/tunnel_signal", Vector3(Level.TUN_CX + 1.75, fy + 2.0, Level.GRATE_Z + 6.0), -PI / 2, level.net)
	# Середина комнат свободна для записок и находок.
	for room in level.rooms:
		_furnish_room(room)


## Обстановка служебной комнаты по её назначению. Координаты — в осях комнаты: +Z смотрит на дверь,
## x — от -w/2 до w/2, z — от -d/2 до d/2. Модели набора смотрят в +Z.
func _furnish_room(room: Dictionary) -> void:
	var c: Vector3 = room["center"]
	var b: Basis = room["basis"]
	var kind: Dictionary = room.get("kind", {"theme": "bytovka", "w": 3.4, "d": 3.4})
	var hw := float(kind["w"]) / 2.0
	var hd := float(kind["d"]) / 2.0
	var put := func(path: String, local: Vector3, yaw: float) -> void:
		var m: Node3D = ProcTex.kit_model(level.net, path)
		m.transform = Transform3D(b * Basis(Vector3.UP, yaw), c + b * local)
	var junk := func(name: String, local: Vector3, scale := 1.0) -> void:
		ExtModels.trash(level.net, name, c + b * local, b.get_euler().y + 0.09, scale)
	# Защитная полоса по трём стенам, без порога на входе.
	var border := ProcTex.flat(Color(0.18, 0.21, 0.19), 0.82)
	var enamel := ProcTex.paint(Color(0.22, 0.34, 0.29), "service_green")
	for side in [-1, 0, 1]:
		var width := hw * 2.0 if side == 0 else hd * 2.0
		var basis := b * Basis(Vector3.UP, -side * PI / 2)
		var wall := c + b * (Vector3(0, 0, -hd) if side == 0 else Vector3(hw * side, 0, 0))
		if kind["theme"] in ["bytovka", "medpunkt", "office"]:
			Geo.box(level.net, wall + Vector3.UP * 0.555, Vector3(width, 1.11, 0.032), enamel, false, basis)
			Geo.box(level.net, wall + Vector3.UP * 1.11, Vector3(width, 0.045, 0.055), border, false, basis)
		Geo.box(level.net, wall + Vector3.UP * 0.053, Vector3(width, 0.106, 0.08), border, false, basis)
	var back := -hd + 0.3     # у задней стены
	var left := -hw + 0.45    # у левой
	var right := hw - 0.45    # у правой
	match str(kind["theme"]):
		"genroom":  # генераторная: дизель посередине (его ставит main), бочки, канистра, кабель, табличка
			put.call("common/fuel_barrel", Vector3(left, 0.0, back + 0.2), 0.3)
			put.call("common/fuel_barrel", Vector3(left + 0.65, 0.0, back + 0.1), 1.1)
			put.call("common/cable_drum", Vector3(right - 0.1, 0.0, back + 0.4), 0.0)
			put.call("common/danger_sign", Vector3(0.0, 1.7, -hd + 0.02), 0.0)
			put.call("common/fire_extinguisher", Vector3(right, 0.0, hd - 0.6), -PI / 2)
		"bytovka":  # бытовка: кровати, стол с плиткой, полка
			put.call("05_service_room/iron_bed", Vector3(left, 0.0, -0.4), 0.0)
			if hw > 2.2:
				put.call("05_service_room/iron_bed", Vector3(left + 1.10, 0.0, back + 1.0), 0.0)
			put.call("05_service_room/small_table", Vector3(right, 0.0, back + 0.3), -PI / 2)
			put.call("01_duty_room/stove_kettle", Vector3(right, 0.72, back + 0.3), -PI / 2)
			put.call("05_service_room/stool", Vector3(right - 0.6, 0.0, back + 0.5), 0.4)
			put.call("05_service_room/wall_shelf", Vector3(hw - 0.12, 1.4, 0.6), -PI / 2)
			put.call("01_duty_room/wall_clock", Vector3(0.0, 1.9, -hd + 0.04), 0.0)
		"sklad":  # склад: стеллажи, бочки, поддоны, коробки
			put.call("01_duty_room/shelf_rack", Vector3(-1.4, 0.0, back), 0.0)
			put.call("01_duty_room/shelf_rack", Vector3(right - 0.1, 0.0, -0.6), -PI / 2)
			put.call("common/fuel_barrel", Vector3(right - 0.1, 0.0, hd - 0.7), 0.0)
			put.call("common/fuel_barrel", Vector3(right - 0.75, 0.0, hd - 0.6), 1.0)
			put.call("common/wooden_pallet", Vector3(left + 0.2, 0.0, 0.6), PI / 2)
			junk.call("CardboardBox_1", Vector3(left + 0.2, 0.14, 0.4))
			junk.call("CardboardBox_3", Vector3(left + 0.3, 0.14, 1.0))
			put.call("06_old_line/wooden_barrel", Vector3(left, 0.0, back + 0.97), 0.0)
		"workshop":  # мастерская: верстак, щит с инструментом, кабельный барабан
			put.call("03_platform/tool_board", Vector3(-1.2, 0.9, -hd + 0.15), 0.0)
			put.call("05_service_room/small_table", Vector3(left, 0.0, -0.2), PI / 2)
			put.call("05_service_room/small_table", Vector3(left, 0.0, 0.55), PI / 2)
			put.call("common/cable_drum", Vector3(right - 0.2, 0.0, back + 0.5), 0.3)
			put.call("05_service_room/bucket", Vector3(right, 0.0, 0.8), 0.0)
			put.call("common/fuel_canister", Vector3(left + 0.1, 0.0, 1.3), 0.5)
			put.call("common/danger_sign", Vector3(hw - 0.02, 1.5, -0.6), -PI / 2)
			junk.call("Wooden_Plank_2", Vector3(right - 0.2, 0.0, -0.3))
		"medpunkt":  # медпункт: койка, аптечка, столик, плакат
			put.call("01_duty_room/cot", Vector3(left + 0.1, 0.0, -0.3), 0.0)
			put.call("01_duty_room/first_aid_box", Vector3(hw - 0.08, 1.45, -0.5), -PI / 2)
			put.call("05_service_room/small_table", Vector3(right, 0.0, back + 0.3), -PI / 2)
			put.call("05_service_room/stool", Vector3(right - 0.55, 0.0, back + 0.55), 0.2)
			put.call("05_service_room/bucket", Vector3(left + 0.2, 0.0, hd - 0.5), 0.0)
			put.call("common/wall_poster_safety", Vector3(-0.8, 1.5, -hd + 0.02), 0.0)
			junk.call("Pills_1", Vector3(right, 0.72, back + 0.2), 0.8)
		"shield":  # щитовая: трубы, таблички «Опасно», огнетушитель, стеллаж
			put.call("common/pipe_run_4m", Vector3(-hw + 0.02, 1.4, 2.0), 0.0)
			ExtModels.fixture(level.net, "switchboard", c + b * Vector3(-0.3, 0, -hd + 0.01), b.get_euler().y)
			put.call("common/danger_sign", Vector3(0.83, 1.6, -hd + 0.02), 0.0)
			put.call("common/fire_extinguisher", Vector3(right, 0.0, hd - 0.5), -PI / 2)
			put.call("01_duty_room/shelf_rack", Vector3(right - 0.1, 0.0, -0.8), -PI / 2)
			put.call("common/cable_drum", Vector3(left + 0.3, 0.0, back + 0.6), 0.0)
			put.call("04_cast_iron_tunnel/tunnel_signal", Vector3(1.6, 1.8, -hd + 0.1), 0.0)
		"office":  # кабинет: стол, схема линии, часы, полка, график обхода
			put.call("05_service_room/small_table", Vector3(-1.3, 0.0, back + 0.35), 0.0)
			put.call("05_service_room/stool", Vector3(-1.3, 0.0, back + 0.9), PI)
			put.call("common/line_scheme_board", Vector3(hw - 0.04, 1.45, -0.4), -PI / 2)
			put.call("01_duty_room/wall_clock", Vector3(-1.3, 1.9, -hd + 0.04), 0.0)
			put.call("05_service_room/wall_shelf", Vector3(-hw + 0.12, 1.4, 0.2), PI / 2)
			put.call("common/wall_poster_schedule", Vector3(1.2, 1.5, -hd + 0.02), 0.0)
			put.call("01_duty_room/field_telephone", Vector3(-1.0, 0.72, back + 0.3), 0.0)
			junk.call("News_Stack", Vector3(-1.6, 0.72, back + 0.3), 0.6)


## Первый проход от лестницы к ключу остаётся пустым. Следы людей — у урны и под скамьёй.
func _spawn_ext_props() -> void:
	var fy := Level.FLOOR_Y
	ExtModels.metro_prop(level, "trash_can", Vector3(-2.61, fy, -35.55), 0.0, 0.75)
	Geo.solid(level, Vector3(-2.61, fy + 0.37, -35.55), Vector3(0.52, 0.74, 0.52))
	ExtModels.metro_prop(level, "metro_map", Vector3(2.94, fy + 1.0, -35.8), -PI / 2, 1.2)
	ProcTex.kit_model(level, "common/line_scheme_board", Vector3(2.965, fy + 1.63, -46.6), -PI / 2)
	ProcTex.kit_model(level, "common/wall_poster_schedule", Vector3(-2.965, fy + 1.61, -40.05), PI / 2)
	for spec in [["TrashBag_2", -2.63, -34.98, 1.2], ["Paper_2", -2.25, -35.3, 0.35],
			["Flat_Can_3", -2.18, -35.65, 1.25], ["Can_2_Crushed", -2.47, -40.26, 0.5],
			["News_Stack", -2.66, -41.0, 0.04], ["Glass_Shards_2", -2.6, -45.65, -0.5]]:
		ExtModels.trash(level, spec[0], Vector3(spec[1], fy, spec[2]), spec[3])
	ExtModels.trash(level, "News_2", Vector3(-2.68, fy + 0.474, -40.86), 1.44)


## В каждом месте — одна причина появления мусора. Ветхая кладка, старый ремонт или чей-то обед.
## Координаты вдоль штольни, проверяем тот же план стен, что для ящиков и вентблоков.
func _spawn_net_ext_props() -> void:
	loose_litter.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = level.net_seed + 1913
	var occupied := {}
	for slots in [VENT_SPOTS, HIDEOUT_SPOTS, WALL_TASK_SPOTS]:
		for s in slots:
			var t: int = s[0]
			occupied[Vector2i(t, roundi(s[2]))] = true
	for crate in CRATE_SPOTS:
		occupied[Vector2i(crate[0], roundi(crate[1]))] = true
	for t in range(-1, Level.BRANCHES.size()):
		var end := level.tunnel_length(t)
		var dist := 16.0
		while dist < end - 6.0:
			var along := Level.TUN_Z0 - dist if t < 0 else dist
			var side := 1 if rng.randi() % 2 else -1
			if level.is_plain(t, along, side, 2.8) and _clear_verge(t, along, occupied):
				_litter_patch(t, along, side, rng)
			dist += rng.randf_range(14.0, 27.0)
		# Видимые опоры у входов в штольни и вдоль перегона. Отступаем от дверей и развилок.
		var dir := Vector3.FORWARD if t < 0 else Level.branch_dir(t)
		var yaw := atan2(-dir.x, -dir.z)
		dist = 5.0 if t < 0 else 14.0
		while dist < end - 4.0:
			var along := Level.TUN_Z0 - dist if t < 0 else dist
			if level.is_plain(t, along, 0, 2.5) and _clear_verge(t, along, occupied):
				ExtModels.fixture(level.net, "hoop", level.floor_point(t, along), yaw, 42.0)
			dist += 12.0


func _clear_verge(t: int, along: float, occupied: Dictionary) -> bool:
	for i in range(-2, 3):
		if occupied.has(Vector2i(t, roundi(along) + i)):
			return false
	return t >= 0 or not _reserved_track(along)


## Правую сторону оставляем для обхода вагонетки и дрезины и для работы у ДД-3.
func _reserved_track(z: float) -> bool:
	return absf(z - Trolley.HOME_Z) <= 4.0 or absf(z - CART_DAY3_Z) <= 3.0 \
		or absf(z - SENSOR_Z) <= 2.0 or absf(z - Cart.PUSH_TO) <= 3.0


func _litter_patch(t: int, along: float, side: int, rng: RandomNumberGenerator) -> void:
	var dir := Vector3.FORWARD if t < 0 else Level.branch_dir(t)
	var angle := atan2(-dir.x, -dir.z)
	var pool: Array = [ExtModels.RUBBLE, ExtModels.SCRAP, ExtModels.PAPER][rng.randi_range(0, 2)]
	for i in rng.randi_range(2, 3):
		var id: String = pool[rng.randi_range(0, pool.size() - 1)]
		var lateral := side * rng.randf_range(1.33, 1.41)
		var at := level.floor_point(t, along + (i - 1) * 0.64, lateral)
		# Верх решётки водостока на уровне пола. Настил в штольнях на 5 мм ниже.
		if t >= 0:
			at.y -= Level.BRANCH_DROP
		var yaw := angle + rng.randf_range(-0.2, 0.2)
		if id == "Rebar":
			yaw += PI / 2
		var debris := ExtModels.trash(level.net, id, at, yaw, rng.randf_range(0.84, 1.0))
		if debris:
			debris.add_to_group("tunnel_litter")
			if id in ExtModels.PAPER or id in ExtModels.CANS:
				loose_litter.register(debris, at, dir, id in ExtModels.PAPER)
		pool = ExtModels.CANS if pool == ExtModels.PAPER else ExtModels.RUBBLE


## Фото Маши на шкафчике меняется от смены к смене: лицо зацарапано, подпись не её рукой, потом фото нет.
const PHOTO := Vector3(Level.SHAFT_X - 3.5 + 0.575, Level.ROOM_Y + 1.49, Level.SHAFT_Z + 1.6)


func _photo_changes(d: int) -> void:
	var photo := Node3D.new()
	photo.add_to_group("day_objects")
	level.add_child(photo)
	photo.position = Vector3(1.598,Level.ROOM_Y+0.808,Level.SHAFT_Z-1.06)
	photo.rotation.y = PI/2
	Geo.box(photo,Vector3(0,0.114,0),Vector3(0.189,0.234,0.026),level.m_wood,false)
	Geo.box(photo,Vector3(0,0.115,0.016),Vector3(0.154,0.195,0.012),ProcTex.flat(Color("ccb68e")),false)
	for i in 1+mini(Game.lost_shifts,2):
		var x := [0.0,-0.049,0.049]
		var ink := ProcTex.flat(Color("291b1c") if i else Color("754434"))
		Geo.sphere(photo,Vector3(x[i],0.133+0.018*int(i>0),0.024),0.021,ink)
		Geo.box(photo,Vector3(x[i],0.082,0.025),Vector3(0.042,0.075,0.006),ink,false)
	if Game.lost_shifts > 0:
		Geo.label(photo,Vector3(0,0.028,0.034),"%02d" % Game.lost_shifts,0,22,Color("e2d2a3"),false,0.0013)
	if d < 4:
		return
	var holder := Node3D.new()
	holder.add_to_group("day_objects")
	add_child(holder)
	if d >= 6:
		# Фотографии нет — только светлый след на краске и мел.
		Geo.box(holder, PHOTO + Vector3(-0.004, -0.04, 0), Vector3(0.006, 0.19, 0.15), ProcTex.flat(Color(0.42, 0.44, 0.42), 0.8), false)
		var chalk := Geo.label(holder, PHOTO + Vector3(0.012, -0.25, 0), tr("СЯДЬ РЯДОМ"), 90, 22, Color(0.85, 0.83, 0.78), true, 0.0022)
		chalk.font = HudWidgets.hand()
		return
	# Лицо зацарапано — тёмные штрихи поверх.
	for i in 5:
		var scratch := Geo.box(holder, PHOTO + Vector3(0.008, randf_range(-0.012, 0.012), randf_range(-0.02, 0.02)), Vector3(0.002, 0.007, 0.07), ProcTex.flat(Color(0.05, 0.04, 0.04), 1.0), false)
		scratch.rotation.x = randf_range(-0.9, 0.9)
	if d >= 5:
		var note := Geo.label(holder, PHOTO + Vector3(0.012, -0.13, 0), tr("папа не придёт"), 90, 18, Color(0.55, 0.08, 0.06), true, 0.0018)
		note.font = HudWidgets.hand()


## Пауки-охотники на стенах (с третьей смены): сидят, пока на них не посветишь.
const LURKERS := {2: 1, 3: 2, 4: 3, 5: 3, 6: 2, 7: 3}
const LURKERS_OLD := {3: 1, 4: 2, 5: 2, 6: 2}


func _spawn_lurkers(d: int) -> void:
	if not ExtModels.ok(ExtModels.HUNTSMAN):
		return
	for i in int(LURKERS.get(d, 0) * float(_budget.get("f", 1.0))):
		var along := randf_range(maxf(day_limit() + 4.0, Level.GRATE_Z + 4.0), Level.TUN_Z0 - 10.0)
		var tr := _mount(-1, -1 if randf() < 0.5 else 1, along, Level.FLOOR_Y + randf_range(1.6, 2.4))
		if not _safe_from_lift(tr.origin):
			continue
		var l := Lurker.new()
		l.player = player
		add_child(l)
		l.place_on_wall(tr.origin, tr.basis.z)
	var lower := level.lower
	if lower.cells.is_empty():
		return
	for i in int(LURKERS_OLD.get(d, 0)):
		var tr := lower.wall_mount(lower.random_cell(2), randf_range(1.7, 2.4))
		if tr.origin == Vector3.ZERO:
			continue
		var l := Lurker.new()
		l.player = player
		add_child(l)
		l.place_on_wall(tr.origin, tr.basis.z)


## Модель-префаб набора со своим светом (светофор): свет гасится вдали, как лампы.
func _kit_light_prop(path: String, pos: Vector3, yaw: float, parent: Node = null) -> void:
	var scene := load(ProcTex.KIT + "prefabs/%s.tscn" % path) as PackedScene
	var n := scene.instantiate() as Node3D
	n.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	(parent if parent else level).add_child(n)
	for l in n.find_children("*", "Light3D", true, false):
		(l as Light3D).add_to_group("cull_light")
		(l as Light3D).shadow_enabled = false


func _spawn_props() -> void:
	_spawn_kit_props()
	_spawn_ext_props()
	ladder = Ladder.new()
	# Лестница — у стены напротив петель люка (петли на северной кромке).
	ladder.setup(Level.SHAFT_X, Level.SHAFT_Z + Level.SHAFT_HALF, -1.0, Level.FLOOR_Y, Level.ROOM_Y,
		Vector3(Level.SHAFT_X, Level.ROOM_Y + 0.05, Level.SHAFT_Z + 1.5))
	add_child(ladder)
	hatch = Hatch.new()
	hatch.ladder = ladder
	hatch.position = Vector3(Level.SHAFT_X, Level.ROOM_Y, Level.SHAFT_Z - Level.SHAFT_HALF)
	add_child(hatch)
	post = DutyPost.new()
	post.name = "DutyPost"
	level.add_child(post)
	post.setup(level, hatch)

	# Телефон на стене у журнала: линия мёртвая — но он звонит.
	phone = WallPhone.new()
	phone.position = Vector3(Level.SHAFT_X + 3.45, Level.ROOM_Y + 1.45, Level.SHAFT_Z + 0.9)
	phone.rotation.y = deg_to_rad(-90.0)
	add_child(phone)
	# Шкафчик снабжения — второй шкафчик у стены, рядом с фото Маши.
	var locker := SupplyLocker.new()
	locker.position = Vector3(Level.SHAFT_X - 3.5 + 0.56, Level.ROOM_Y + 1.5, Level.SHAFT_Z + 2.25)
	locker.rotation.y = deg_to_rad(90.0)
	add_child(locker)
	journal = Journal.new()
	journal.position = Vector3(Level.SHAFT_X + 2.9, Level.ROOM_Y, Level.SHAFT_Z - 1.6)
	journal.rotation.y = deg_to_rad(-90.0)
	add_child(journal)
	radio = RadioSet.new()
	radio.position = Vector3(Level.SHAFT_X + 2.70, Level.ROOM_Y + 0.805, Level.SHAFT_Z - 1.15)
	radio.rotation.y = deg_to_rad(-70.0)
	add_child(radio)

	cart = Cart.new()
	add_child(cart)
	trolley = Trolley.new()
	trolley.main = self
	add_child(trolley)
	generator = Generator.new()
	generator.level = level
	generator.position = Vector3(-2.4, Level.FLOOR_Y, -44.6)
	generator.rotation.y = deg_to_rad(90.0)
	add_child(generator)


## Новая сеть тоннелей (каждую смену; после провала — та же): геометрия, места, обстановка, резервные дизели.
func _build_network(seed_value: int, shift := 1) -> void:
	var t0 := Time.get_ticks_msec()
	level.generate_network(seed_value, shift == Game.LAST_DAY)
	var t1 := Time.get_ticks_msec()
	METRO_CAR_Z = Level.map_z(-390.0)
	for i in OLD_DAY_LIMIT_Z.size():
		var z: float = OLD_DAY_LIMIT_Z[i]
		if z <= -1000.0:
			DAY_LIMIT_Z[i] = -100000.0
		elif z <= -321.0:
			DAY_LIMIT_Z[i] = Level.GRATE_Z + 1.5
		elif z >= 0.0:
			DAY_LIMIT_Z[i] = z
		else:
			DAY_LIMIT_Z[i] = level.plain_along(-1, Level.map_z(z), 0, 3.0)
	_make_spots(shift)
	_spawn_net_props()
	if _smoke:
		print("NET seed=%d trunk=%d branches=%d rooms=%d lamps=%d geo=%dms props=%dms" % [seed_value, int(Level.TUN_Z0 - Level.GRATE_Z),
			Level.BRANCHES.size(), level.rooms.size(), level.lamps.size(), t1 - t0, Time.get_ticks_msec() - t1])


## Места для объектов по нынешней сети: через каждые ~9 м стены — вентблок, шкаф, ящик, место под поручение
## или ничего. Зерно — от сети, так что после провала всё на тех же местах.
func _make_spots(shift: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = level.net_seed + 77
	# Ограждение сбоку за шестым пикетом оставляет рельсы и дальние комнаты доступными.
	_trace_z = Level.TUN_Z0 - 6 * Level.PICKET_STEP - 5.0
	while not level.is_plain(-1, _trace_z, -1, 3.0) and _trace_z > DAY_LIMIT_Z[2] + 8.0:
		_trace_z -= 1.0
	VENT_SPOTS = [[-2, 0, -43.0, tr("В-1")]]
	CRATE_SPOTS = [[-2, -46.5, 0.0]]
	HIDEOUT_SPOTS = [[-2, 1, -34.0]]
	WALL_TASK_SPOTS = []
	WEB_SPOTS = []
	CABLE_SPOTS = []
	var tunnels: Array = [-1]
	for i in Level.BRANCHES.size():
		tunnels.append(i)
	# Даже при неудачном броске фильтры и задвижки доступны до ограждения смены 2.
	var vent_n := 2
	for t in tunnels:
		if t == level.hidden_branch:
			continue  # в потайной штольне ничего не лежит и не висит
		var length := level.tunnel_length(t)
		var along := 6.0
		var last_web := -100.0
		while along < length - 2.0:
			var a: float = Level.TUN_Z0 - along if t < 0 else along
			var side := 1 if rng.randf() < 0.5 else -1
			var reserved: bool = t < 0 and _reserved_track(a)
			if reserved:
				side = -1
			elif t < 0 and absf(a - _trace_z) < 3.0:
				side = 1
			if level.is_plain(t, a, side, 2.5):
				var roll := rng.randf()
				if roll < 0.085:
					VENT_SPOTS.append([t, side, a, tr("В-%d") % vent_n])
					vent_n += 1
				elif roll < 0.17:
					CRATE_SPOTS.append([t, a, side * 1.25])
				elif roll < 0.26:
					HIDEOUT_SPOTS.append([t, side, a])
				elif roll < 0.62:
					WALL_TASK_SPOTS.append([t, side, a])
					if t < 0 and rng.randf() < 0.25:
						CABLE_SPOTS.append([side, a])
			if not reserved and along - last_web > 45.0 and level.is_plain(t, a, 0, 3.0) and along > 15.0:
				WEB_SPOTS.append([t, a])
				last_web = along + rng.randf_range(0.0, 25.0)
			along += rng.randf_range(7.0, 11.0)
	var early := VENT_SPOTS.filter(func(s): return s[0] == -1 and s[2] > DAY_LIMIT_Z[2]).size()
	for spot in WALL_TASK_SPOTS.duplicate():
		if early >= 2:
			break
		if spot[0] == -1 and spot[2] > DAY_LIMIT_Z[2]:
			VENT_SPOTS.append([spot[0], spot[1], spot[2], tr("В-%d") % vent_n])
			WALL_TASK_SPOTS.erase(spot)
			CABLE_SPOTS.erase([spot[1], spot[2]])
			vent_n += 1
			early += 1
	# У ДД-3 обходчик должен заметить второго человека, за следами — решить,
	# кому отдать доклад. Наряд второй смены не уводит дальше этого места.
	if shift == 2:
		_prepare_first_run()
	# Паутина — от станции вглубь (по глубине корня), чтобы раскладка шла по порядку.
	WEB_SPOTS.sort_custom(func(x, y): return _depth_of(x[0], x[1]) < _depth_of(y[0], y[1]))
	# Кабель третьей смены искрит там, куда в третью смену можно дойти.
	var lim3: float = DAY_LIMIT_Z[3]
	CABLE_SPOTS = CABLE_SPOTS.filter(func(c): return float(c[1]) > lim3 + 3.0)
	if CABLE_SPOTS.is_empty():
		CABLE_SPOTS = [[-1, level.plain_along(-1, Level.map_z(-152.0), -1, 2.5)]]
	if Level.BRANCHES.size() > 1:
		FUSE_DAY4 = [1, 1, level.plain_along(1, float(Level.BRANCHES[1]["length"]) - 8.0, 1, 2.0)]


func _before_tracks(slot: Array) -> bool:
	return slot[0] == -1 and slot[2] > _trace_z + 2.0 and not _reserved_track(slot[2])


## Если по пути к завалу не выпало даже двух вентблоков, используем свободные
## крепления. Места для заданий выбираются до расстановки мусора и кабелей.
func _prepare_first_run() -> void:
	var vents_on_route := 0
	for slot in VENT_SPOTS:
		if _before_tracks(slot):
			vents_on_route += 1
	var occupied := {}
	for slots in [VENT_SPOTS, HIDEOUT_SPOTS, WALL_TASK_SPOTS]:
		for s in slots:
			if s[0] == -1:
				occupied[roundi(s[2])] = true
	for s in CRATE_SPOTS:
		if s[0] == -1:
			occupied[roundi(s[1])] = true
	for z in range(-65, int(_trace_z) + 3, -5):
		if _reserved_track(z) or not level.is_plain(-1, z, 0, 2.5):
			continue
		if occupied.has(z - 1) or occupied.has(z) or occupied.has(z + 1):
			continue
		var side := 1 if z % 2 == 0 else -1
		if vents_on_route < 2:
			VENT_SPOTS.append([-1, side, float(z), tr("В-%d") % (VENT_SPOTS.size() + 1)])
			vents_on_route += 1
		elif not WALL_TASK_SPOTS.any(func(s): return _before_tracks(s) and absf(s[2] - z) < 10):
			WALL_TASK_SPOTS.append([-1, side, float(z)])


## Глубина точки по сети: z развилки на основном тоннеле плюс путь по штольне.
func _depth_of(tunnel: int, along: float) -> float:
	if tunnel == -2:
		return 0.0
	if tunnel == -1:
		return Level.TUN_Z0 - along
	return Level.TUN_Z0 - Level.branch_root_z(tunnel) + along


## Объекты сети: вентблоки, ящики, шкафы, двери комнат, резервные дизели, обстановка и мусор.
func _spawn_net_props() -> void:
	vents.clear()
	crates.clear()
	doors.clear()
	_door_of.clear()
	reserves.clear()
	var fy := Level.FLOOR_Y
	var net := level.net
	for s in VENT_SPOTS:
		var v := Vent.new()
		v.vent_name = s[3]
		v.transform = _mount(s[0], s[1], s[2], fy + 1.4)
		net.add_child(v)
		vents.append(v)
	for s in CRATE_SPOTS:
		var crate := FilterCrate.new()
		crate.position = _floor(s[0], s[1], s[2])
		crate.rotation.y = randf_range(-0.3, 0.3)
		net.add_child(crate)
		crates.append(crate)
	for i in HIDEOUT_SPOTS.size():
		var h: Array = HIDEOUT_SPOTS[i]
		var cab := Hideout.new()
		cab.bench = i % 3 == 2
		var t: int = h[0]
		if t == -2:
			cab.position = Vector3(2.55, Level.FLOOR_Y, float(h[2]))
			cab.rotation.y = deg_to_rad(-90.0)
		else:
			var axis := Vector3.FORWARD if t < 0 else Level.branch_dir(t)
			var right := Vector3(-axis.z, 0.0, axis.x)
			cab.position = level.floor_point(t, float(h[2]), float(h[1]) * 1.05)
			var front := -right * float(h[1])
			cab.rotation.y = atan2(front.x, front.z)
		net.add_child(cab)
	for ri in level.rooms.size():
		var room: Dictionary = level.rooms[ri]
		if room.get("gen", false):
			# Резервный дизель посреди генераторной, панелью к проёму.
			var g := Generator.new()
			g.reserve = true
			g.level = level
			var b: Basis = room["basis"]
			g.transform = Transform3D(b, (room["center"] as Vector3) + b * Vector3(0.4, 0.0, -0.3))
			net.add_child(g)
			reserves.append(g)
			continue
		var door := RoomDoor.new()
		door.transform = room["door"]
		net.add_child(door)
		doors.append(door)
		_door_of[ri] = door
	_spawn_net_kit_props()
	_spawn_net_ext_props()


# --- Смена дня ---------------------------------------------------------------

## retry — смена начинается заново после провала: обходчик уже внизу, рация при нём.
func start_day(d: int, retry := false) -> void:
	_shift_id += 1
	var arrival_id := _shift_id
	player.arriving = true
	busy = true
	collapsing = false
	surveillance.reset()
	siding.reset()
	post.shift(d)
	concourse.reset(d)
	var resume := retry or (_net_fresh and Game.active_run)
	if d != Game.LAST_DAY or not resume:
		Game.lift_floor = 0
	var at_lift := Game.lift_floor > 0
	haunting.reset(retry)
	hud.clear_messages()
	ambience.silence(0.0)
	Game.shift_seconds = 0.0
	Meta.new_shift(d)
	Game.day = d
	score.select_theme(d)
	Game.fear = 0.0
	Game.ended = false
	# Каждая смена — своя сеть тоннелей (после провала — та же).
	if not retry:
		if _net_fresh:
			_net_fresh = false
		else:
			_net_seed = randi()
			_build_network(_net_seed, d)
	level.set_hidden_open(false)
	_budget = _make_budget(d)
	if not debug_flag("s_tasks"):
		Game.build_tasks(d)
	var restored := Game.restore_work(d, resume)
	Game.network_seed = _net_seed
	if not debug_flag("s_save"):
		Game.save_day(d)
	for n in get_tree().get_nodes_in_group("day_objects"):
		n.queue_free()

	if not debug_flag("novents"):
		_setup_vents_and_crates(d)
	if not debug_flag("nowebs"):
		_spawn_webs(d)
	if not debug_flag("nospiders"):
		_spawn_spiders(d)
	if not debug_flag("nonotes"):
		_spawn_notes(d)
	if not debug_flag("noaccess"):
		_setup_access(d)
	if not debug_flag("norooms"):
		_setup_rooms(d)
	_spawn_finds(d)
	# Сорвался в шахту — повтор смены с самого верха: рация на столе, пистолет в ящике, лестница впереди.
	var below := at_lift or ((retry or restored) and not _retry_top and d != Game.LAST_DAY - 1)
	_retry_top = false
	_spawn_threats(d, below)
	_setup_lower(d, retry)
	_spawn_lurkers(d)
	_photo_changes(d)
	_setup_power(d)
	_spawn_task_devices(d)
	signal_story = SignalStory.new()
	signal_story.main = self
	add_child(signal_story)
	_reported = false
	_ambush_time = 0.0
	_post = null
	if d <= Game.FINAL_DAY:
		Game.line_cut = false
	elif Game.line_cut:
		journal.show_wire()
	post.hang_sheet(d)
	_station_t = 0.0
	dispatcher.collapse_mode = false
	# На третий день вагонетка уезжает в тоннель сама.
	if not debug_flag("s_misc"):
		cart.position = Vector3(Level.TUN_CX, Level.FLOOR_Y, CART_DAY3_Z if d == 3 else -40.0)
		if restored and "cartpush" in Game.completed:
			cart.position.z = Cart.PUSH_TO
		trolley.reset()
		level.set_grate_open(d == Game.FINAL_DAY or d == Game.LAST_DAY)
		level.set_breach(d == Game.LAST_DAY)
		level.tunnel_lights_off = d == Game.LAST_DAY
		level.reset_pickets()
		phone.stop()
		level.blackout = false
		stalker.hide_now()
		hatch.set_open(d == 4)
		cart.reset_for_day(d)
	if not debug_flag("noradio"):
		radio.reset()
		if d == 4 or d > Game.FINAL_DAY:
			radio.take_away()
	if not debug_flag("s_disp"):
		dispatcher.reset_shift()

	if not debug_flag("s_reset"):
		player.reset_for_day(SPAWN, SPAWN_YAW, START_BATTERY)
		if d == 4:
			player.has_radio = true
	if d == Game.LAST_DAY:
		# Что собрал в шестую смену — с собой.
		player.has_pistol = bool(Game.gear.get("pistol", true))
		player.ammo = int(Game.gear.get("ammo", 6))
		player.batteries = int(Game.gear.get("batteries", Player.MAX_BATTERIES))
		player.battery = 100.0
	if below:
		player.global_position = SignalStory.lift_stop(Game.lift_floor) if at_lift else BOTTOM_SPAWN
		player.rotation.y = 0.0
		hatch.set_open(true)
		if d <= Game.FINAL_DAY:
			radio.take_away()
			player.has_radio = true
			Game.report("radio")
			if PISTOL_ROUNDS[d] > 0:
				player.has_pistol = true
				player.ammo = PISTOL_ROUNDS[d]
	player.drain_mult = 1.0 + (mini(d, Game.FINAL_DAY) - 1) * 0.15
	_fear_peak = 0.0
	if d == Game.FINAL_DAY:
		Achievements.unlock("shift5")
	player.input_locked = true

	if not debug_flag("s_dir"):
		director.start_day(d)
		horror.start_day(d)
		dread.start_day(d)
	if not debug_flag("s_fade"):
		hud.set_black()
		if retry or restored or at_lift:
			hud.show_title(tr("Смена %d") % d, tr(DAY_SUBTITLES[d]), 2.5)
		else:
			hud.show_record(d, (tr("Смена %d") % d) + "   /   " + tr(DAY_SUBTITLES[d]))
		await get_tree().create_timer(3.0, false).timeout
		if arrival_id != _shift_id:
			return
		await hud.fade_to(0.0, 2.0).finished
		if arrival_id != _shift_id:
			return
	player.arriving = false
	player.input_locked = false
	busy = false
	hud.show_sheet()
	if debug_flag("flashoff"):
		player.flashlight_on = false
	if debug_flag("select2"):
		player.hold("burner")
	if debug_flag("lookup"):
		player.debug_look(0.9, 0.0)
	if debug_flag("lookback"):
		player.debug_look(0.0, PI)
	if debug_flag("lookleft"):
		player.debug_look(0.0, PI / 2)
	if restored and d == 2 and below:
		dispatcher.briefing(d)
	elif d == 6 and Game.line_cut:
		phone.ring([["m_call",tr("Папа?.. Папа, ты где?")]])
	elif d in [2, 4, 6] and not below:
		phone.ring(PHONE_CALLS[d])
	elif not retry and not restored and PHONE_CALLS.has(d):
		# Звонок с поверхности — пока обходчик ещё наверху.
		signal_story.create_tween().tween_callback(func():
			if not busy and player.global_position.y > Level.ROOM_Y - 2.0:
				if d == 7 and not Game.answered_door:
					phone.ring([["m_phone_outside", "Пап, он всю ночь просидел у лифта. Я не открыла. Я ведь правильно сделала?"]])
				else:
					phone.ring(PHONE_CALLS[d])).set_delay(3.0)
	if at_lift:
		Game.say(tr("Этаж %d. Двери закрываются.") % Game.lift_floor, Game.WHISPER, 4.0)
	elif restored:
		Game.say(tr("Путевой лист восстановлен. Выполненные работы зачтены. Tab — открыть лист."), Game.SYSTEM, 5.0)
	elif retry and not below:
		Game.say(tr("Очнулся у люка. Как поднялся — не помню. Вниз — только по скобам."), Game.THOUGHT, 4.5)
	elif retry:
		Game.say(tr("Снова внизу. Голова гудит. Ещё раз — и осторожнее."), Game.THOUGHT, 4.0)
	elif not debug_flag("s_say"):
		Game.say(DAY_THOUGHTS[d], Game.THOUGHT, 6.0)
		if d <= Game.FINAL_DAY:
			if d == 1 and Game.path_marks == 0:
				var clue := tr("На столе рация. Справа от неё Машин рисунок.")
				if Game.took_sheet:
					clue = tr("Рация на столе. Машин рисунок я приколол справа.")
				elif Game.home_signal:
					clue = tr("Машин рисунок висит у рации. Я же оставил его над кроватью.")
				Game.say(clue, Game.SYSTEM, 4.5)
			elif d == 4:
				Game.say(tr("Рация уже на поясе. Кто оставил люк открытым?"), Game.SYSTEM, 4.5)
			elif d == 3:
				Game.say(tr("Снизу гудит дизель. Кто запустил его до меня?"), Game.THOUGHT, 4.5)
			else:
				Game.say(tr("На столе шипит рация — диспетчер ждёт."), Game.SYSTEM, 3.5)
		if d in [1,2,6,7] and not Meta.operation_paid():
			Game.say(tr("Снабжение принимает переводы для Маши. Осталось собрать %d ₽.") % (Meta.OPERATION_COST - Meta.savings), Game.SYSTEM, 4.5)
		if d == 5:
			Game.say(tr("На втором пути загорелся сигнал. Вход в вестибюль за лестницей."), Game.SYSTEM, 5.0)


func end_day() -> void:
	if busy:
		return
	busy = true
	Meta.pay_once("shift", Meta.shift_pay(Game.day), tr("смена закрыта"))
	# Достижения за смену.
	if Game.day == 1:
		Achievements.unlock("shift1")
	if not player.ran_today:
		Achievements.unlock("quiet")
	if _fear_peak <= Achievements.fear_max() * 0.5:
		Achievements.unlock("brave")
	player.input_locked = true
	Game.play_ui(Sfx.click())
	await hud.fade_to(1.0, 1.5).finished
	if Game.day == Game.LAST_DAY - 1:
		Game.gear = {"pistol": player.has_pistol, "ammo": player.ammo, "batteries": player.batteries}
	start_day(mini(Game.day + 1, Game.LAST_DAY))


# --- Старая линия -------------------------------------------------------------

## С третьей по шестую смену пролом в правой стене тоннеля открыт — за ним старая линия.
## Каждую смену она другая (после провала — та же, и там, где упал, лежит вещмешок с находками).
func _setup_lower(d: int, retry: bool) -> void:
	var lower := level.lower
	entry_crate = null
	_in_lower = false
	_carried_ids.clear()
	level.set_old_breach(LOWER_CELLS.has(d))
	if not LOWER_CELLS.has(d):
		lower.clear()
		_lost = {}
		return
	if not retry or _lower_seed == 0:
		_lower_seed = _net_seed ^ 0x4848
		_lost = {}
		_lower_taken = Meta.banked.duplicate()
	lower.generate(_lower_seed, LOWER_CELLS[d])
	if d == 3 and int(lower.cells[lower.goal]["dist"]) * LowerLine.CELL >= LONG_PLATFORM_WALK:
		# Слева под первой лампой, за границей пути через пролом.
		entry_crate = FilterCrate.new()
		entry_crate.position = lower.center(LowerLine.ENTRY) + Vector3(-2.05, 0, -1.16)
		lower.add_child(entry_crate)
		entry_crate.set_contents(0, 1)
	_spawn_storerooms(d)
	# Сюжет: на четвёртую смену в самом низу — жетон Седьмого, на шестую — патроны.
	if d == 4 and Game.has_open_task("token"):
		_lower_pickup("token", 1, lower.center(lower.goal) + Vector3(0.6, 0.05, 0.4))
	if d == 6:
		for i in 2:
			_lower_pickup("ammo", 3, lower.floor_spot(lower.random_cell(3)))
	for i in LOWER_RELICS[d]:
		var c := lower.random_cell(2, false)
		# Две из прежних находок оставлены у колеи, остальные требуют поиска.
		if i < 2:
			c = lower.rail_route[(i+1)*lower.rail_route.size()/3]
		var r: Array = RELICS.pick_random()
		var deep := float(lower.cells[c]["dist"]) / maxf(1.0, float(lower.cells[lower.goal]["dist"]))
		var at := lower.floor_spot(c)
		if i < 2:
			var next: Vector2i = lower.rail_route[(i+1)*lower.rail_route.size()/3 + 1]
			var forward := LowerLine.dir_world(next-c)
			at = lower.center(c) + forward*1.75 + Vector3(-forward.z,.06,forward.x)*.84
		_lower_pickup("relic", int(round(float(r[1]) * (0.7 + 0.8 * deep) / 5.0)) * 5, at, r[0], "relic%d" % i)
	for kind in ["bolts"]:
		_lower_pickup(kind, 3, lower.floor_spot(lower.random_cell(2)), "", "free_" + kind)
	if not _lost.is_empty():
		_lower_pickup("bag", int(_lost["amount"]), _lost["pos"])
	var chalk: Array = LOWER_CHALK.get(d, [])
	for text in chalk:
		var tr := lower.wall_mount(lower.random_cell(2), randf_range(1.3, 1.9))
		if tr.origin == Vector3.ZERO:
			continue
		var l := Geo.label(self, tr.origin, text, 0.0, 72, Color(0.85, 0.83, 0.78, 0.85), true, 0.0035)
		l.basis = tr.basis
		l.rotate_object_local(Vector3.FORWARD, randf_range(-0.06, 0.06))
		l.add_to_group("day_objects")
	_spawn_lower_hideouts(int(LOWER_HIDEOUTS.get(d, 0)))
	var posts := lower.patrol_spots(LOWER_LISTENERS[d], LOWER_CRAWLERS[d], d == 3)
	for i in posts.size():
		if i < LOWER_LISTENERS[d]:
			spawn_listener(lower.center(posts[i]))
		else:
			spawn_crawler(lower.floor_spot(posts[i]))


## Шкафы у глухих стен: сначала в залах, потом в тупиках, не у самой лестницы.
func _spawn_lower_hideouts(count: int) -> void:
	var lower := level.lower
	var spots: Array[Vector2i] = []
	for c in lower.cells:
		if c != LowerLine.ENTRY and c != lower.goal and not lower.locked.has(c) and (lower.cells[c]["kind"] == "hall" or (lower.cells[c]["links"] as Array).size() == 1):
			spots.append(c)
	spots.shuffle()
	spots.sort_custom(func(a, b): return lower.cells[a]["kind"] == "hall" and lower.cells[b]["kind"] != "hall")
	for i in mini(count, spots.size()):
		var tr := lower.wall_mount(spots[i], 0.0)
		if tr.origin == Vector3.ZERO:
			continue
		var cab := Hideout.new()
		cab.transform = Transform3D(tr.basis, tr.origin + tr.basis.z * (Hideout.D / 2.0 + 0.03))
		cab.position.y = LowerLine.Y
		cab.add_to_group("day_objects")
		add_child(cab)


## Служебки: тупик-коридор за аркой с решёткой на замке; внутри аптечка, батарейка, патроны или болты
## и ящик с инструментом на продажу. Ключ — у останков в другом конце линии, подальше от главного хода.
func _spawn_storerooms(d: int) -> void:
	var lower := level.lower
	var plan: Array = STOREROOMS.get(d, [0, 0.0])
	var count := int(plan[0]) + (1 if lower.rng.randf() < float(plan[1]) else 0)
	var main_path := lower._path(LowerLine.ENTRY, lower.goal)
	var spots: Array[Vector2i] = []
	for c in lower.cells:
		var links: Array = lower.cells[c]["links"]
		if c != LowerLine.ENTRY and c != lower.goal and lower.cells[c]["kind"] == "corridor" and links.size() == 1 \
				and int(lower.cells[c]["dist"]) >= 3:
			spots.append(c)
	for n in mini(count, spots.size()):
		if spots.is_empty():
			break
		var c: Vector2i = spots[lower.rng.randi_range(0, spots.size() - 1)]
		spots.erase(c)
		var number := n + 1
		lower.locked[c] = number
		var front: Vector2i = lower.cells[c]["links"][0]
		var into := LowerLine.dir_world(c - front)
		var door := StoreDoor.new()
		door.number = number
		door.transform = Transform3D(Basis(Vector3.UP, atan2(into.x, into.z)), lower.link_point(front, c))
		add_child(door)
		# Добыча — в глубине тупика.
		var base := lower.center(c) + into * 0.6
		var side := Vector3(into.z, 0.0, -into.x)
		var loot := [["medkit", 1, ""], ["battery", 1, ""], ["bolts", 4, ""],
			["relic", 120 + 10 * lower.rng.randi_range(0, 4), tr("ящик с инструментом")]]
		for k in loot.size():
			var at := base + side * (-0.9 + 0.6 * k) + Vector3(0, 0.05, 0)
			_lower_pickup(loot[k][0], int(loot[k][1]), at, str(loot[k][2]), "store%d_%d" % [number, k])
		# Ключ: подальше от двери и не на главном пути — в тупике или зале, у останков.
		var near := []
		var far := []
		for k2 in lower.cells:
			if lower.locked.has(k2) or k2 == LowerLine.ENTRY or int(lower.cells[k2]["dist"]) < 3:
				continue
			if lower._path(k2, front).size() - 1 < 3:
				continue
			var nook: bool = (lower.cells[k2]["links"] as Array).size() == 1 or lower.cells[k2]["kind"] == "hall"
			(far if nook and not main_path.has(k2) else near).append(k2)
		var pool: Array = far if not far.is_empty() else near
		if pool.is_empty():
			pool = [LowerLine.ENTRY]
		var kc: Vector2i = pool[lower.rng.randi_range(0, pool.size() - 1)]
		spots.erase(kc)  # Не запирать ключ в следующей кладовой.
		var spot := lower.center(kc) + Vector3(lower.rng.randf_range(-0.7, 0.7), 0.0, lower.rng.randf_range(-0.7, 0.7))
		var bones := Remains.new()
		bones.pose = "lying"
		bones.position = spot
		bones.rotation.y = lower.rng.randf() * TAU
		add_child(bones)
		_lower_pickup("key", number, spot + bones.basis * Vector3(0.35, 0.03, -0.2), "", "key%d" % number)


func _first_pickup(kind: String) -> Pickup:
	for n in get_tree().get_nodes_in_group("day_objects"):
		var p := n as Pickup
		if p and p.kind == kind and not p.is_queued_for_deletion():
			return p
	return null


## Предмет в старой линии. id — чтобы после провала смены уже подобранное не появилось снова.
func _lower_pickup(kind: String, amount: int, pos: Vector3, title := "", id := "") -> Pickup:
	if id != "" and _lower_taken.has(id):
		return null
	var p := Pickup.new()
	if id != "" and kind != "key":
		p.on_taken = func():
			_lower_taken[id] = true
			if kind == "relic":
				_carried_ids.append(id)
	elif kind == "bag":
		p.on_taken = func():
			_carried_ids.append_array(_lost["ids"])
			_lost = {}
	p.kind = kind
	p.amount = amount
	p.title = title
	p.position = pos
	p.rotation.y = randf() * TAU
	add_child(p)
	return p


## Каждый кадр, пока есть старая линия: карта открывается по мере обхода, платформа — цель.
func _update_lower() -> void:
	var lower := level.lower
	var p := player.global_position
	var inside := lower.contains(p)
	if inside != _in_lower and not busy:
		_in_lower = inside
		if inside:
			Game.report("descend")
			Game.say_once("old_line", tr("Кирпич. Свод. Дореволюционная кладка — старше тоннеля. Рация здесь молчит. Тихо... слишком."), Game.THOUGHT, 5.0)
		elif player.loot > 0:
			# Вынес находки в тоннель — их засчитывают.
			for id in _carried_ids:
				Meta.banked[id] = true
			Meta.earn(player.loot, tr("находки из старой линии"))
			player.set_loot(0)
			_carried_ids.clear()
	if not inside:
		return
	lower.visit(p)
	if lower.cell_of(p) == lower.goal and Game.has_open_task("platform"):
		Game.report("platform")
		Game.say(tr("«Пролетарская». 1913 год. У стены наш половик. Я в воскресенье сам его пылесосил."), Game.THOUGHT, 5.0)


## Смена провалена (сорвался, страх взял верх) — начинается заново. Игра всегда сложная.
func fail_day(reason: String, top := false) -> void:
	if busy:
		return
	busy = true
	Game.trace_channel(true)
	var failed_shift := _shift_id
	_retry_top = top or Game.day == Game.LAST_DAY - 1
	player.input_locked = true
	stalker.hide_now()
	# Упал в старой линии с находками — вещмешок останется там же (линия после провала та же).
	if player.loot > 0 and level.lower.contains(player.global_position):
		_lost = {"pos": Vector3(player.global_position.x, LowerLine.Y + 0.05, player.global_position.z), "amount": player.loot + int(_lost.get("amount", 0)),
			"ids": _carried_ids + _lost.get("ids", [])}
	Game.play_ui(Sfx.sting(), 0.0)
	await hud.fade_to(1.0, 0.5).finished
	if failed_shift != _shift_id:
		return
	var wake := tr("\n\nТы очнёшься наверху, у люка.") if _retry_top else tr("\n\nТы очнёшься на станции. Закрытые работы зачтены.")
	if Game.lift_floor > 0:
		wake = "\n\n" + tr("У табло лифта. Этаж %d.") % Game.lift_floor
	hud.show_title(tr("СМЕНА ПРОВАЛЕНА"), reason + wake, 2.5)
	await get_tree().create_timer(4.0).timeout
	# Отложенный повтор не должен выдавать рацию и открывать люк уже в следующей смене.
	if failed_shift == _shift_id:
		start_day(Game.day, true)


func panic() -> void:
	fail_day(tr("Страх оказался сильнее. Ты очнулся у лестницы и не помнишь, сколько пролежал."))


## Финал пятого дня, часть 1: за решёткой тоннель начинает рушиться — бежать.
## Дальше — одна из четырёх концовок:
##   1. доложил диспетчеру, где он, — у станции его уже ждут;
##   2. не доложил и поднялся по лестнице — ещё две смены, а в седьмую — вагон метро за проломом;
##   3. прочитал все записки и запер решётку изнутри.
##   4. добрался до седьмой смены и дождался Маши.
func ending() -> void:
	if collapsing or busy:
		return
	collapsing = true
	hatch.set_open(false)
	_post = RelayPost.new()
	signal_story.add_child(_post)
	_post.disconnected.connect(_disconnect_line)
	Game.tasks.clear()
	Game.add_task("escape", tr("Вернуться к лестнице. Диспетчер вызывает на 08."), 1)
	stalker.hide_now()
	stalker.pursue(Vector3(Level.TUN_CX, Level.FLOOR_Y, Level.GRATE_Z - 46.0))
	Game.play_ui(Sfx.rumble(), 0.0)
	player.flicker(0.8)
	Game.say(tr("Обвал вскрыл вентшахту. Чувствуешь сквозняк? Беги к лестнице!"), Game.SYSTEM, 5.0)
	_rumble_t = 0.0
	_rock_t = 0.0
	_call_t = 5.0
	_station_t = 0.0
	dispatcher.collapse_mode = true
	if Game.notes_count() >= Game.NOTES_TOTAL:
		signal_story.create_tween().tween_callback(func():
			if collapsing:
				Game.say(tr("Девять листков сложились в чертёж. На нём решётка и моя подпись."), Game.WHISPER, 5.0)).set_delay(4.0)


## Обвал во время бегства: камни с потолка, тряска, гул, диспетчер требует доклада.
func _update_collapse(delta: float) -> void:
	var p := player.global_position
	var below := p.y < Level.FLOOR_Y + 5.0
	player.extra_shake = 0.018 if below else 0.008
	Game.fear = minf(Game.fear, 85.0)
	_rumble_t -= delta
	if _rumble_t <= 0.0:
		_rumble_t = randf_range(5.5, 10.0)
		Game.play_ui(Sfx.rumble(), -6.0 if below else -12.0)
		if randf() < 0.4:
			player.flicker(0.3)
	if not _reported and dispatcher.collapse_mode:
		_call_t -= delta
		if _call_t <= 0.0:
			_call_t = 44.0
			dispatcher.collapse_call()
	if below and p.z < Level.TUN_Z0:
		_rock_t -= delta
		if _rock_t <= 0.0:
			_rock_t = randf_range(0.25, 0.7)
			_drop_rock(p + Vector3(randf_range(-1.4, 1.4), 0, randf_range(-6.0, 4.0)))
	# Наверху — выбрался.
	if p.y > Level.ROOM_Y - 1.0 and not player.climbing:
		stalker.hide_now()
		_ending_climb()
		return
	# Если промолчал, крышка остаётся закрытой до последних скоб.
	if player.climbing and p.y > Level.ROOM_Y - 6.0 and not hatch.is_open:
		hatch.set_open(true,true)
		Game.play_at(Sfx.creak(), hatch.global_position)
	if _reported and player.climbing:
		_final_scene()
		return
	if not below or p.z < Level.TUN_Z0:
		return
	if stalker.mode == "pursuit":
		stalker.hide_now()
	_post.approach(_reported)
	player.climb_mult = 5.0
	_station_t += delta
	if _reported:
		if _ambush_time == 0.0:
			hatch.set_open(true,true)
			Game.play_at(Sfx.creak(),player.global_position + Vector3.UP*2)
			Game.say(tr("Наверху скрипит крышка. На табло над стеклом зажглась стрелка."),Game.THOUGHT,3.8)
		_ambush_time += delta
		var deadline := 19.0 if Game.filed_by_hand else 13.0
		if p.z > -36.5 or _ambush_time >= deadline:
			_final_scene()
	elif _station_t > 45.0 and not player.climbing:
		_final_scene()


func _disconnect_line() -> void:
	if not collapsing:
		return
	Game.line_cut = true
	dispatcher.collapse_mode = false
	dispatcher.stop()
	hatch.set_open(false,true)
	journal.show_wire()
	Game.write_diary(tr("Крышка захлопнулась. Голос за стеклом оборвался на полуслове.") if _reported else tr("Провод у меня в руке. За стеклом пусто."))
	_reported = false
	_station_t = 0.0


func _drop_rock(pos: Vector3) -> void:
	var rock := Geo.box(self, Vector3(pos.x, Level.FLOOR_Y + 3.0, pos.z), Vector3.ONE * randf_range(0.2, 0.5), level.m_concrete, false)
	rock.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	rock.add_to_group("day_objects")
	var tw := create_tween()
	tw.tween_property(rock, "position:y", Level.FLOOR_Y + 0.15, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(rock.queue_free).set_delay(8.0)


## Концовка 1: ответ на доклад доходит до квартиры.
func _final_scene() -> void:
	collapsing = false
	busy = true
	dispatcher.collapse_mode = false
	player.extra_shake = 0.0
	player.input_locked = true
	if player.climbing:
		player.stop_climb(Vector3(Level.SHAFT_X + 0.5, Level.FLOOR_Y + 0.05, Level.SHAFT_Z - 2.0))
	if player.hiding:
		player.exit_hide()
	# Он стоит у подножия лестницы.
	var pos := Vector3(Level.SHAFT_X, Level.FLOOR_Y, Level.SHAFT_Z + 0.2)
	var to := pos - player.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	player.hold("")
	player.flashlight_on = true
	player.battery = maxf(player.battery, 40.0)
	stalker.appear(pos, "nest", 999.0)
	Game.play_ui(Sfx.sting(), 0.0)
	await get_tree().create_timer(1.2).timeout
	# Рывок.
	var target := player.global_position + player.forward_flat() * 0.6
	target.y = Level.FLOOR_Y
	var tw := create_tween()
	tw.tween_property(stalker, "global_position", target, 0.35).set_ease(Tween.EASE_IN)
	await tw.finished
	Game.play_ui(Sfx.unlock(), -1.0)
	ambience.silence(9.0)
	hud.set_black()
	hud.set_ingame(false)
	stalker.hide_now()
	await get_tree().create_timer(2.5).timeout
	await _play_final("report")
	Achievements.unlock("ending1")
	_finish(tr("Концовка 1 из 4 — «Доклад принят»"))


## Не доложил и выбрался наверх: в журнале — запись его почерком. Дальше — шестая и седьмая смены
## и концовка 2 (вагон метро за проломом, см. ending_metro).
func _ending_climb() -> void:
	Meta.pay_once("shift", Meta.shift_pay(Game.day), tr("смена закрыта"))
	collapsing = false
	busy = true
	dispatcher.collapse_mode = false
	dispatcher.stop()
	player.extra_shake = 0.0
	player.input_locked = true
	var to := journal.global_position - player.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	if Game.line_cut:
		Game.say(tr("В журнале лежит обрезанный провод. Медь ещё тёплая."),Game.THOUGHT,4.0)
	else:
		Game.say(tr("Выбрался... Живой. В журнале смен — свежая запись. Моим почерком: «Смена сдана. Восьмой»."), Game.THOUGHT, 5.0)
	await get_tree().create_timer(3.0).timeout
	Game.say(tr("Я оставил его внизу.") if Game.line_cut else tr("Я этого не писал."), Game.THOUGHT, 3.0)
	Game.play_at(Sfx.rung(), Vector3(Level.SHAFT_X, Level.ROOM_Y - 4.0, Level.SHAFT_Z), 0.0)
	await get_tree().create_timer(1.2).timeout
	Game.play_at(Sfx.rung(), Vector3(Level.SHAFT_X, Level.ROOM_Y - 3.0, Level.SHAFT_Z), 2.0)
	await hud.fade_to(1.0, 2.0).finished
	# За дверью дежурки уже его квартира.
	hud.show_title(tr("ПОДНЯЛСЯ"), tr("На двери дежурки номер моей квартиры."), 3.0)
	await get_tree().create_timer(4.0).timeout
	start_day(Game.LAST_DAY - 1)


## Концовка 3: все записки прочитаны — решётка заперта изнутри.
func _ending_seal() -> void:
	if busy or not collapsing:
		return
	collapsing = false
	busy = true
	dispatcher.collapse_mode = false
	dispatcher.stop()
	player.extra_shake = 0.0
	stalker.hide_now()
	player.input_locked = true
	level.set_grate_open(false)
	Game.play_at(Sfx.clank(), Vector3(Level.TUN_CX, Level.FLOOR_Y + 1.2, Level.GRATE_Z), 4.0)
	Game.say(tr("Щёлкнул засов. Грохот стих. Стало тихо... впервые за пять ночей — тихо."), Game.THOUGHT, 5.0)
	await hud.fade_to(1.0, 1.8).finished
	await _play_final("seal")
	Achievements.unlock("ending3")
	_finish(tr("Концовка 3 из 4 — «Изнутри»"))


## Концовка 2 (седьмая смена): сел в вагон за проломом — поезд трогается. Голос из динамика.
func ending_metro() -> void:
	if busy:
		return
	busy = true
	Game.report("exit")
	player.input_locked = true
	stalker.hide_now()
	for n in get_tree().get_nodes_in_group("biters"):
		n.queue_free()
	Game.say(tr("Двери открыты. Внутри тепло и пусто. На сиденье — тетрадь. Моя."), Game.THOUGHT, 4.0)
	await get_tree().create_timer(2.0).timeout
	await hud.fade_to(1.0, 1.5).finished
	hud.set_ingame(false)
	# Поезд трогается и уходит в темноту.
	var train := AudioStreamPlayer.new()
	train.stream = Sfx.engine()
	train.pitch_scale = 0.45
	train.volume_db = -6.0
	add_child(train)
	train.play()
	Game.play_ui(Sfx.rumble(), 0.0)
	var tw := create_tween()
	tw.tween_property(train, "pitch_scale", 0.8, 6.0)
	await _play_final("train")
	train.queue_free()
	Achievements.unlock("ending2")
	_finish(tr("Концовка 2 из 4 — «Последний поезд»"))


func _play_final(branch: String) -> void:
	dispatcher.stop()
	hud.clear_messages()
	hud.set_ingame(false)
	player.input_locked = true
	for n in get_tree().get_nodes_in_group("biters"):
		n.queue_free()
	curtain = preload("res://scripts/channel/curtain.gd").new()
	curtain.position = Vector3(0,200,0)
	curtain.branch = branch
	Game.outcome = branch
	add_child(curtain)
	hud.fade_to(0.0,.62)
	if branch == "report":
		signal_story.play_pattern(curtain.flat.worker.global_position + Vector3.UP)
	await curtain.finished
	await hud.fade_to(1.0,.7).finished
	player.camera.current = true
	curtain.queue_free()
	curtain = null


func _ending_line(branch: String) -> String:
	match branch:
		"report":
			if _reported:
				return tr("Я доложил, где я. Дома на мой голос открыли дверь.")
			return tr("Я замешкался у лестницы. Он поднялся первым.")
		"train":
			return tr("Я сел в вагон. Маша так и не услышала наш стук.")
		"seal":
			return tr("Девять листков сложились в чертёж. Я запер решётку изнутри.")
		"home":
			if Game.answered_door:
				return tr("Я дождался Маши. Но в третью смену я ответил ему.")
			return tr("Я погасил фонарь у двери и дал Маше время дойти.")
	return ""


func _finish(which: String) -> void:
	Game.ended = true
	Game.trace_channel()
	# Архив после титров должен помнить выбор у двери и ритм этой игры.
	# Историю очистит явный запуск новой игры.
	Game.save_day(1, false)
	hud.set_black()
	var masha := tr("Деньги на операцию Маши отложены. Хватило.") if Meta.operation_paid() \
		else tr("На операцию Маши отложено %d из %d ₽.") % [Meta.savings, Meta.OPERATION_COST]
	hud.show_title("HOPE LIGHT", which + "\n" + _ending_line(Game.outcome) + "\n" + masha + "\n\n" + KeyLayout.hint(tr("E — смена 08     R — новая игра     Esc — в меню")), 0.0)


## Концовка 4: ждать у двери вместо того, чтобы зайти в вагон.
func ending_home() -> void:
	if busy or Game.day != Game.LAST_DAY:
		return
	busy = true
	Game.report("exit")
	player.input_locked = true
	stalker.hide_now()
	hud.set_ingame(false)
	ambience.silence(16.0)
	await get_tree().create_timer(1.5).timeout
	Game.play_at(Sfx.unlock(), signal_story.door.global_position + Vector3.UP, -3.0)
	await hud.fade_to(1.0, 2.0).finished
	await _play_final("home")
	Achievements.unlock("home")
	_finish(tr("Концовка 4 из 4 — «По эту сторону»"))


func _setup_vents_and_crates(d: int) -> void:
	for v in vents:
		v.set_dirty(false)
	for c in crates:
		c.set_contents(0, 0)
	var need := Game.task_target("filters") if Game.has_open_task("filters") else 0
	if d == 1 and need == 1:
		vents[0].set_dirty(true)
	elif need > 0:
		# Сначала фильтры ближе к станции, включая открытые штольни.
		var candidates: Array = []
		for i in range(1, vents.size()):
			var spot: Array = VENT_SPOTS[i]
			if d == 2 and not _before_tracks(spot):
				continue
			if _reachable(spot[0], spot[2]):
				candidates.append(vents[i])
		candidates.sort_custom(func(a, b): return a.global_position.z > b.global_position.z)
		if candidates.size() < need:
			candidates.append(vents[0])
		for i in mini(need, candidates.size()):
			candidates[i].set_dirty(true)
	# Запасные фильтры и батарейки разложены по ящикам — их надо искать.
	var pool: Array = []
	for i in range(1, crates.size()):
		if _reachable(CRATE_SPOTS[i][0], CRATE_SPOTS[i][1]):
			pool.append(crates[i])
	# Один фильтр на станции, остальные в ближайшем ящике по пути.
	var spare_b: int = _budget.get("batteries", 1)
	var nearby := pool
	if d == 2 and need > 0:
		# Запас нужен до второго фильтра. У дальнего ящика остаются батареи.
		var last := Level.TUN_Z0
		for vent in vents:
			if vent.dirty:
				last = minf(last, vent.position.z)
		nearby = pool.filter(func(c): return c.position.z > last and absf(c.position.x - Level.TUN_CX) < Level.TUN_HW)
	# На первых длинных перегонах одна батарейка из общего запаса лежит
	# у дизеля. Взять её надо самому, как и остальные припасы.
	var at_station := 1 if d <= 3 or nearby.is_empty() else 0
	spare_b -= at_station
	var here := need if d == 1 or nearby.is_empty() else mini(1, need)
	crates[0].set_contents(here, at_station)
	generator.supplies = crates[0]
	if need > here:
		var nearest: FilterCrate = nearby.reduce(func(a, b): return a if a.global_position.z > b.global_position.z else b)
		nearest.set_contents(need - here, 0)
	while spare_b > 0 and not pool.is_empty():
		var c: FilterCrate = pool.pick_random()
		c.set_contents(c.filters, c.batteries + 1)
		spare_b -= 1
		if c.batteries >= 2:
			pool.erase(c)


func _spawn_webs(d: int) -> void:
	if Game.task_target("webs") > 0 and not Game.has_open_task("webs"):
		return
	# Оставляем свободными вид на двойника и путь вагонетки до ПК 2.
	var open: Array = WEB_SPOTS.filter(func(sp): return _reachable(sp[0], sp[1]))
	if d == 2:
		open = open.filter(func(sp): return sp[0] != -1 or sp[1] < DOUBLE_Z - 2 or sp[1] > SENSOR_Z + 2)
	if Game.has_open_task("cartpush"):
		open = open.filter(func(sp): return sp[0] != -1 or sp[1] < Cart.PUSH_TO - 3.0)
	var count: int = mini(int(_budget.get("webs", WEBS_PER_DAY[mini(d, WEBS_PER_DAY.size() - 1)])), open.size())
	if d == 1:
		# Два свободных участка в первом перегоне. Дрезина остаётся за ними.
		open = [[-1, -87.0], [-1, -147.0]]
		count = 2
	if d == 2 and Game.has_open_task("webs"):
		# Три преграды по дороге к следам. Паутина по углам тоже засчитывается.
		for z in [-79.0, -147.0, -191.0]:
			var at := level.plain_along(-1, z, 0, 2.0)
			if _reserved_track(at) or (at >= DOUBLE_Z - 2 and at <= SENSOR_Z + 2):
				at = z
			spawn_block_web(-1, at)
		open = open.filter(func(sp): return sp[0] != -1 or sp[1] < _trace_z - 20)
		count = mini(open.size(), maxi(0, count - 3))
	for k in count:
		var spot: Array = open[k if d == 1 else int(float(k) * open.size() / count)]
		if spot[0] == -1 and Game.lift_floor > 0 and absf(spot[1] - SignalStory.lift_stop(Game.lift_floor).z) < 3.0:
			continue
		spawn_block_web(spot[0], spot[1])
	for i in int((3 + d * 2) * float(_budget.get("f", 1.0))):
		var left := randf() < 0.5
		var y := Level.FLOOR_Y + randf_range(2.0, 2.6)
		var x := Level.wall_x(-1 if left else 1, y, 0.5)
		var z := randf_range(-56.0, maxf(day_limit() + 3.0, Level.GRATE_Z + 3.0))
		if level.is_plain(-1, z, -1 if left else 1, 1.0):
			spawn_small_web(Vector3(x, y, z), randf_range(0.9, 1.4))
	spawn_small_web(Vector3(-2.6, Level.FLOOR_Y + 3.4, -36.0), 1.2)
	if d == Game.FINAL_DAY:
		# Гнездо за решёткой.
		for i in 12:
			var x := randf_range(Level.LEFT_X + 0.5, Level.RIGHT_X - 0.5)
			spawn_small_web(Vector3(x, Level.FLOOR_Y + randf_range(0.8, 2.8), Level.map_z(randf_range(-368.0, -329.0))), randf_range(1.2, 2.0))


func spawn_block_web(tunnel: int, along: float, regrown := false) -> Web:
	var w := Web.new()
	w.size = Vector2(Level.TUN_HW * 2.0, Level.TUN_H)
	w.blocking = true
	w.regrown = regrown
	w.position = level.floor_point(tunnel, along) + Vector3(0, Level.TUN_H / 2.0, 0)
	w.rotation.y = level.cross_yaw(tunnel) + randf_range(-0.12, 0.12)
	add_child(w)
	return w


func spawn_small_web(pos: Vector3, web_size := 1.2) -> Web:
	var w := Web.new()
	w.size = Vector2(web_size, web_size)
	w.blocking = false
	w.position = pos
	w.rotation = Vector3(0, randf_range(-0.4, 0.4), randf_range(-0.5, 0.5))
	add_child(w)
	return w


## Паутина «вырастает» за спиной на месте уже сожжённой (только в основном тоннеле).
func regrow_web_behind(pz: float) -> bool:
	for spot in WEB_SPOTS:
		if spot[0] != -1:
			continue
		var z: float = spot[1]
		if z > pz + 8.0 and z < pz + 45.0 and not _has_web_near(z):
			spawn_block_web(-1, z, true)
			return true
	return false


func _has_web_near(z: float) -> bool:
	for n in get_tree().get_nodes_in_group("webs"):
		var w := n as Web
		if w and w.blocking and not w.is_dead() and absf(w.position.z - z) < 1.5 and absf(w.position.x - Level.TUN_CX) < 1.0:
			return true
	return false


func _spawn_spiders(d: int) -> void:
	if d == 1:
		# Первый паук — на станции, чтобы познакомиться.
		_add_spider(-3.0, Vector3.RIGHT, -40.0, 3.0)
	for i in int((d + 1) * float(_budget.get("f", 1.0))):
		var left := randf() < 0.5
		var z := randf_range(maxf(day_limit() + 6.0, Level.GRATE_Z + 12.0), -60.0)
		# Не в камерах развилок и не у дверей — там стены другие.
		z = level.plain_along(-1, z, -1 if left else 1, 5.0)
		_add_spider(Level.wall_x(-1 if left else 1, Level.FLOOR_Y + 1.5, 0.02), Vector3.RIGHT if left else Vector3.LEFT, z, 5.0)


## Паук-«гонец» на стене основного тоннеля (бежит от «Другого» и пропадает).
func add_runner_spider(z: float, left: bool) -> Spider:
	return _add_spider(Level.wall_x(-1 if left else 1, Level.FLOOR_Y + 1.5, 0.02), Vector3.RIGHT if left else Vector3.LEFT, z, 2.0)


func _add_spider(wall_x: float, wall_normal: Vector3, z: float, range_z: float) -> Spider:
	var s := Spider.new()
	s.main = self
	s.player = player
	s.wall_x = wall_x
	s.normal = wall_normal
	s.home_z = z
	s.range_z = range_z
	s.floor_y = Level.FLOOR_Y
	add_child(s)
	return s


func _spawn_notes(d: int) -> void:
	for day in NOTES:
		if day > d:
			continue
		for n in NOTES[day]:
			var t: int = n[0]
			var along: float = n[2]
			# Отметки старой схемы — в нынешнюю сеть, на ближайшую свободную стену.
			if t == -1:
				along = level.plain_along(-1, Level.map_z(along), n[1], 1.5)
			elif t >= 0:
				along = level.plain_along(t, float(Level.BRANCHES[t]["length"]) * 0.8, n[1], 1.5)
			write_chalk(t, n[1], along, float(n[3]), n[4])


## Надпись мелом на стене (пропадает со сменой).
func write_chalk(tunnel: int, side: int, along: float, height: float, text: String) -> Label3D:
	var tr := _mount(tunnel, side, along, Level.FLOOR_Y + height)
	var l := Geo.label(self, tr.origin, text, 0.0, 72, Color(0.85, 0.83, 0.78, 0.85), true, 0.0035)
	l.basis = tr.basis
	l.rotate_object_local(Vector3.FORWARD, randf_range(-0.06, 0.06))
	l.add_to_group("day_objects")
	return l


# --- Доступ, комнаты, угрозы -------------------------------------------------

func day_limit() -> float:
	return DAY_LIMIT_Z[clampi(Game.day, 0, DAY_LIMIT_Z.size() - 1)]


## Открыт ли сегодня этот участок.
func _reachable(tunnel: int, along: float) -> bool:
	if tunnel == -2:
		return true
	if tunnel == -1:
		return along > day_limit() + 1.0
	if tunnel == level.hidden_branch and not level.hidden_open:
		return false
	return Game.day >= BRANCH_OPEN_FROM and Level.branch_root_z(tunnel) > day_limit()


## Развилка штольни открыта сегодня (без учёта того, есть ли сейчас потайная штольня).
func _reachable_root(tunnel: int) -> bool:
	return Game.day >= BRANCH_OPEN_FROM and Level.branch_root_z(tunnel) > day_limit()


## Ограждения на закрытых участках и схема на карте.
func _setup_access(d: int) -> void:
	var limit := day_limit()
	if limit > Level.GRATE_Z + 2.0:
		var f := Fence.new()
		f.position = Vector3(Level.TUN_CX, Level.FLOOR_Y, limit)
		add_child(f)
	for i in Level.BRANCHES.size():
		if not _reachable(i, 0.0) and Level.branch_root_z(i) > limit and int(Level.BRANCHES[i]["parent"]) < 0 \
				and i != level.hidden_branch:
			var f := Fence.new()
			f.position = level.floor_point(i, Level.JUNCTION_BRANCH + 1.0)
			f.rotation.y = level.cross_yaw(i)
			add_child(f)
	refresh_map()


## Схема: открытые штольни и комнаты (потайная штольня появляется на схеме, только когда она есть).
func refresh_map() -> void:
	var open: Array = []
	for i in Level.BRANCHES.size():
		if _reachable(i, 0.0):
			open.append(i)
	var rooms_open: Array = []
	for r in ROOM_SCHEDULE.get(Game.day, []):
		rooms_open.append(level.story_rooms[r[0]])
	if _fuse_room_open():
		rooms_open.append(level.story_rooms[0])
	hud.update_map(day_limit(), open, rooms_open)


func _fuse_room_open() -> bool:
	return Game.day == 2 and Game.task_target("fuse") > 0


## Каждую смену открыты другие комнаты: в них останки и записки прежних обходчиков.
func _setup_rooms(d: int) -> void:
	for door in doors:
		door.set_open(false)
	if _fuse_room_open():
		_door_of[level.story_rooms[0]].set_open(true)
	var k := 0
	for entry in ROOM_SCHEDULE.get(d, []):
		var ri: int = level.story_rooms[entry[0]]
		if _door_of.has(ri):
			_door_of[ri].set_open(true)
		var room: Dictionary = level.rooms[ri]
		var c: Vector3 = room["center"]
		var b: Basis = room["basis"]
		var bones := Remains.new()
		bones.pose = "sitting" if k % 2 == 0 else "lying"
		# Сидящий опирается на дальнюю стену. Центр у входа оставляем для записки.
		var back := -float(room["kind"]["d"]) * 0.5
		var remains_at := Vector3(0.42, 0, back + 0.42) if bones.pose == "sitting" else Vector3(0.45, 0, -0.98)
		bones.position = c + b * remains_at
		bones.basis = b * Basis(Vector3.UP, -0.12 if bones.pose == "sitting" else 0.3)
		add_child(bones)
		var mat_at := Vector3(remains_at.x, 0, maxf(back + 0.72, remains_at.z))
		var bedding := ProcTex.kit_model(self, "05_service_room/remains_bedding", c + b * mat_at, b.get_euler().y, false)
		bedding.add_to_group("day_objects")
		_spawn_note(entry[1], c + b * Vector3(-0.22, 0.012, 0.35))
		# Переноска освещает записку, не закрывая её для луча взаимодействия.
		var lamp_at := c + b * Vector3(-0.40, 0, -0.19)
		var cage := ExtModels.fixture(self, "lantern", lamp_at, b.get_euler().y - 0.25)
		cage.add_to_group("day_objects")
		Geo.cylinder(cage, Vector3(0, 0.196, 0), 0.074, 0.19, ProcTex.emissive(Color(1.0, 0.64, 0.25), 3.0))
		var lamp := OmniLight3D.new()
		lamp.position = lamp_at + Vector3.UP * 0.26
		lamp.light_color = Color(1.0, 0.6, 0.3)
		lamp.omni_range = 5.5
		lamp.light_energy = 0.84
		lamp.add_to_group("fear_light")
		lamp.add_to_group("cull_light")
		lamp.add_to_group("day_objects")
		add_child(lamp)
		k += 1
	if d == Game.FINAL_DAY:
		var nest := Remains.new()
		nest.position = Vector3(Level.TUN_CX - 0.6, Level.FLOOR_Y, Level.map_z(-341.0))
		nest.rotation.y = 0.7
		add_child(nest)
		_spawn_note("n9", Vector3(Level.TUN_CX + 0.4, Level.FLOOR_Y, Level.map_z(-339.0)))


## Находки: лежат с определённой смены и пропадают навсегда, когда их подобрали.
func _spawn_finds(d: int) -> void:
	var spots := {
		"pills1": _room_spot(0, Vector3(1.2, 0, -1.2)),
		"pills2": level.floor_point(0, float(Level.BRANCHES[0]["length"]) - 8.0, 1.3),
		"pills3": level.floor_point(2, float(Level.BRANCHES[2]["length"]) - 8.0, -1.3),
		"lens": level.floor_point(-1, Level.map_z(-229.0), -1.35),
		"cell": level.floor_point(1, float(Level.BRANCHES[1]["length"]) - 7.0, -1.3),
		"duck": _room_spot(5, Vector3(1.1, 0, 0.9)),
	}
	for id in Achievements.FINDS:
		if Achievements.has_find(id) or d < int(Achievements.FINDS[id][0]):
			continue
		var f := Find.new()
		f.find_id = id
		if id == "sponjik":
			# Надпись мелом у самого пола, за генератором.
			f.transform = _mount(-2, 0, -47.6, Level.FLOOR_Y + 0.45)
		else:
			f.position = spots[id]
			f.rotation.y = randf() * TAU
		add_child(f)


## Точка в сюжетной комнате index (0–5) — в её осях.
func _room_spot(index: int, local: Vector3) -> Vector3:
	var room: Dictionary = level.rooms[level.story_rooms[index]]
	return room["center"] + (room["basis"] as Basis) * local


func _spawn_note(id: String, pos: Vector3) -> void:
	var n := Note.new()
	n.note_id = id
	n.title = NOTE_TEXTS[id][0]
	n.text = NOTE_TEXTS[id][1]
	n.hud = hud
	n.position = pos
	add_child(n)


## С третьей ночи: оружейный ящик на столе, патроны в тоннелях, существа в темноте.
## После провала (retry) обходчик начинает внизу — пистолет тогда сразу при нём, ящика наверху нет.
func _spawn_threats(d: int, retry := false) -> void:
	if PISTOL_ROUNDS[d] > 0 and not (retry and d <= Game.FINAL_DAY):
		var gun := Pickup.new()
		gun.kind = "pistol"
		gun.amount = PISTOL_ROUNDS[d]
		gun.position = Vector3(Level.SHAFT_X + 2.75, Level.ROOM_Y + 0.81, Level.SHAFT_Z - 2.05)
		gun.rotation.y = deg_to_rad(80.0)
		add_child(gun)
	# Расходники — равномерно по открытой сети (бюджет смены, с небольшим запасом).
	for kind in ["ammo", "bolts", "medkit"]:
		var amount := {"ammo": 3, "bolts": 3, "medkit": 1}[kind] as int
		for pos in _spread_spots(int(_budget.get(kind + ("s" if kind == "medkit" else ""), 0)), 20.0):
			var box := Pickup.new()
			box.kind = kind
			box.amount = amount
			box.position = pos
			box.rotation.y = randf() * TAU
			add_child(box)
	for pos in _spread_spots(int(_budget.get("creatures", CREATURES_PER_DAY[d])), 60.0):
		if _safe_from_lift(pos):
			spawn_crawler(pos)
	for pos in _spread_spots(int(_budget.get("biters", 0)), 50.0):
		if _safe_from_lift(pos):
			spawn_biter(pos)


# За пять секунд заставки ползун может пройти ещё 8 м до того, как увидит фонарь.
const LIFT_CLEARANCE := maxf(Crawler.SIGHT_LIT, Biter.SIGHT_LIT) + 10.0


func _safe_from_lift(pos: Vector3) -> bool:
	return Game.lift_floor == 0 or SignalStory.lift_stop(Game.lift_floor).distance_to(pos) > LIFT_CLEARANCE


func spawn_crawler(pos: Vector3) -> Crawler:
	var c := Crawler.new()
	c.player = player
	c.level = level
	c.speed = 2.1 + (Game.day - 3) * 0.3
	c.hp = 2 if Game.day < 5 else 3
	c.position = pos + Vector3(0, 0.1, 0)
	add_child(c)
	return c


func spawn_listener(pos: Vector3) -> Listener:
	var l := Listener.new()
	l.player = player
	l.level = level
	l.position = pos + Vector3(0, 0.1, 0)
	l.rotation.y = randf() * TAU
	add_child(l)
	return l


func spawn_biter(pos: Vector3) -> Biter:
	var b := Biter.new()
	b.player = player
	b.level = level
	b.position = pos + Vector3(0, 0.1, 0)
	add_child(b)
	return b


## Генератор: заглушен, в баке — сколько осталось. Канистры спрятаны в тоннелях.
func _setup_power(d: int) -> void:
	generator.reset(GEN_FUEL[d])
	var rng := RandomNumberGenerator.new()
	rng.seed = level.net_seed + d * 31
	for g in reserves:
		g.reset(0.0 if d == Game.LAST_DAY else rng.randf_range(30.0, 50.0))
	if d in [3, Game.LAST_DAY - 1] or "generator" in Game.completed:
		generator.run()
	_lamps_power = level.power_on
	level.lower.set_lamps_powered(_lamps_power)
	# Канистры: часть — в открытых сегодня генераторных (у резервных дизелей), остальное — по сети.
	var cans: int = _budget.get("canisters", 0)
	var spots: Array[Vector3] = []
	for g in reserves:
		if spots.size() < cans / 2 and g.global_position.z > day_limit() + 2.0:
			spots.append(g.global_position + g.global_transform.basis * Vector3(-1.1, 0.05, 0.6))
	spots.append_array(_spread_spots(cans - spots.size(), 25.0))
	for pos in spots:
		var can := Pickup.new()
		can.kind = "fuel"
		can.position = pos
		can.rotation.y = randf() * TAU
		add_child(can)


## Устройства для поручений смены, письмо дочери, засов решётки.
func _spawn_task_devices(d: int) -> void:
	var marks: Array = []
	if d == 1:
		marks.append([SignalKey.POSITION, "08", "knock"])
	if d == 3:
		marks.append([Vector3(Level.TUN_CX, Level.FLOOR_Y, CART_DAY3_Z), tr("Вагонетка"), "inspect:cart"])
	if LOWER_CELLS.has(d):
		marks.append([Vector3(Level.RIGHT_X, Level.FLOOR_Y, Level.OLD_BREACH_Z), tr("Пролом · ПК %d") % Level.BREACH_PK])
	if d in [5, 7]:
		marks.append([Vector3(Level.LEFT_X, Level.FLOOR_Y, Level.GRATE_Z - 28.0), "48"])
	if d > 1 and Game.has_open_task("filters"):
		for vent in vents:
			if vent.dirty:
				marks.append([vent.global_position, tr("Фильтр"), "filters", vent])
		for box in crates:
			if box.filters > 0:
				marks.append([box.global_position, tr("Запас"), "filters", box])
	pump = null
	var letter := Note.new()
	letter.note_id = "masha"
	letter.title = LETTER[0]
	letter.text = LETTER[1]
	letter.hud = hud
	letter.position = Vector3(Level.SHAFT_X - 3.1, Level.ROOM_Y + 0.745, Level.SHAFT_Z + 0.35)
	add_child(letter)
	if d == 2:
		var trace := preload("res://scripts/props/track_trace.gd").new()
		trace.position = Vector3(Level.LEFT_X + .22, Level.FLOOR_Y, _trace_z)
		add_child(trace)
		marks.append([trace.global_position, tr("Завал"), "inspect:end", trace])
	if Game.has_open_task("sensor"):
		var sensor := TaskDevice.new()
		sensor.kind = "sensor"
		sensor.transform = level.wall_mount(-1, 1, SENSOR_Z, Level.FLOOR_Y + 1.5)
		add_child(sensor)
		marks.append([sensor.global_position, tr("ДД"), "sensor"])
	if Game.has_open_task("cable"):
		var reachable := CABLE_SPOTS.filter(func(c): return float(c[1]) > maxf(day_limit() + 3.0, Level.TUN_Z0 - 130.0))
		if d == 2:
			# Кабель чинят при выключенном дизеле. Держим его на первом перегоне.
			reachable = []
			for spot in WALL_TASK_SPOTS:
				if _before_tracks(spot) and spot[2] > -106:
					reachable.append([spot[1], spot[2]])
		var spot: Array = reachable[level.net_seed % reachable.size()] if not reachable.is_empty() else [-1, level.plain_along(-1, -88.0, -1, 2.5)]
		var cable := TaskDevice.new()
		cable.kind = "cable"
		cable.generator = generator
		cable.transform = level.wall_mount(-1, spot[0], spot[1], Level.FLOOR_Y + 1.7)
		add_child(cable)
		marks.append([cable.global_position, tr("Кабель"), "cable"])
	if Game.has_open_task("water"):
		var axis := Level.branch_dir(FLOOD_BRANCH)
		var right := Vector3(-axis.z, 0.0, axis.x)
		pump = TaskDevice.new()
		pump.kind = "pump"
		pump.position = level.floor_point(FLOOD_BRANCH, FLOOD_FROM - 2.0, 1.1)
		pump.rotation.y = atan2(-right.x, -right.z)
		add_child(pump)
		marks.append([pump.global_position, tr("Насос"), "water"])
		var flood_len: float = float(Level.BRANCHES[FLOOD_BRANCH]["length"]) - FLOOD_FROM
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.08, 0.1, 0.07, 0.82)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.05
		mat.metallic = 0.4
		var water := Geo.box(self, level.floor_point(FLOOD_BRANCH, FLOOD_FROM + flood_len / 2.0) + Vector3(0, 0.35, 0),
			Vector3(3.6, 0.02, flood_len), mat, false, Basis(Vector3.UP, atan2(axis.x, axis.z)))
		water.add_to_group("day_objects")
		pump.water = water
	_used_spots = []
	if Game.has_open_task("fuse"):
		var spot: Array = FUSE_DAY4 if d == 4 else _pick_wall_spots(1)[0]
		var box := _wall_device("fuse", spot, 1)
		marks.append([box.global_position, tr("Щ"), "fuse"])
		var fuse := Pickup.new()
		fuse.kind = "fuse"
		var rooms: Array = ROOM_SCHEDULE[d]
		var room_id: int = 0 if _fuse_room_open() else rooms[level.net_seed % rooms.size()][0]
		fuse.position = _room_spot(room_id, Vector3(.35, 0, .9))
		add_child(fuse)
		marks.append([fuse.global_position, tr("Вставка"), "fuse", fuse])
	if Game.has_open_task("valves"):
		var positions := _pick_wall_spots(3, 15.0)
		for index in positions.size():
			var number: int = Game.valve_order[index]
			var device := _wall_device("valve", positions[index], number)
			marks.append([device.global_position, tr("З-%d") % number, "valves", device])
	if Game.has_open_task("relay"):
		var i := 1
		for spot in _pick_wall_spots(3, 20.0):
			var device := _wall_device("relay", spot, i)
			marks.append([device.global_position, tr("Р"), "relay", device])
			i += 1
		var crate := Pickup.new()
		crate.kind = "relays"
		crate.amount = 3
		crate.position = RELAY_BOX
		crate.rotation.y = PI / 2
		add_child(crate)
		marks.append([crate.global_position, tr("ЗИП"), "relay", crate])
	if Game.has_open_task("photo"):
		var i := 1
		for spot in _pick_wall_spots(3, 15.0):
			var device := _wall_device("photo", spot, i)
			marks.append([device.global_position, tr("ТО-%d") % i, "photo", device])
			i += 1
		_photo_reveal = randi_range(1, 3) if randf() < 0.75 else -1
	if Game.has_open_task("cartpush"):
		marks.append([Vector3(Level.TUN_CX, Level.FLOOR_Y, Cart.PUSH_TO), tr("ПК 2"), "cartpush"])
	if d in [3, 4, 5, 7]:
		_spawn_track_bells()
	hud.set_map_marks(marks)
	if d == Game.LAST_DAY:
		var car := MetroCar.new()
		car.main = self
		car.position = Vector3(Level.TUN_CX, Level.FLOOR_Y, METRO_CAR_Z)
		add_child(car)
	if d == Game.FINAL_DAY:
		var lock := GrateLock.new()
		lock.main = self
		lock.transform = level.wall_mount(-1, 1, Level.GRATE_Z - 0.5, Level.FLOOR_Y + 1.1)
		add_child(lock)


## На свободных креплениях. Соседние звонки не должны перекрывать друг друга.
func _spawn_track_bells() -> void:
	var last := Level.TUN_Z0
	var branches := {}
	for spot in WALL_TASK_SPOTS:
		var tunnel: int = spot[0]
		var along: float = spot[2]
		if not _reachable(tunnel, along) or _used_spots.has(spot):
			continue
		if tunnel == -1:
			if last - along < 45 or along < Level.GRATE_Z + 3 or CABLE_SPOTS.has([spot[1], along]):
				continue
			last = along
		elif branches.has(tunnel) or along > 52.0 or spot == FUSE_DAY4:
			continue
		else:
			branches[tunnel] = true
		var bell := preload("res://scripts/props/track_bell.gd").new()
		bell.transform = _mount(tunnel, spot[1], along, Level.FLOOR_Y + 1.36)
		add_child(bell)


## Свободные места на стенах для поручений: открытые сегодня, не занятые, не ближе min_gap друг к другу.
func _pick_wall_spots(n: int, min_gap := 12.0) -> Array:
	var cand: Array = []
	for s in WALL_TASK_SPOTS:
		if _reachable(s[0], s[2]) and not _used_spots.has(s):
			cand.append(s)
	# Выбор стабилен при загрузке. Сначала берём точки по пути к сюжетной цели.
	var route_end := _trace_z if Game.day == 2 else Level.OLD_BREACH_Z
	var rng := RandomNumberGenerator.new()
	rng.seed = level.net_seed + 172
	var ranked := []
	for s in cand:
		var depth := _depth_of(s[0], s[2])
		var detour := maxf(0, depth - (Level.TUN_Z0 - route_end))
		if Game.day == 2 and not _before_tracks(s):
			detour += 1000
		if s[0] >= 0:
			detour += 20.0 + float(s[2])
		ranked.append([detour + rng.randf_range(0, 38), s])
	ranked.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	for entry in ranked:
		var s: Array = entry[1]
		if out.size() >= n:
			break
		var p := _mount(s[0], s[1], s[2], Level.FLOOR_Y).origin
		var ok := true
		for o in out:
			ok = ok and _mount(o[0], o[1], o[2], Level.FLOOR_Y).origin.distance_to(p) >= min_gap
		if ok:
			out.append(s)
	out.sort_custom(func(a, b): return _depth_of(a[0], a[2]) < _depth_of(b[0], b[2]))
	_used_spots.append_array(out)
	return out


func _wall_device(kind: String, spot: Array, index: int) -> TaskDevice:
	var dev := TaskDevice.new()
	dev.kind = kind
	dev.index = index
	dev.main = self
	dev.transform = _mount(spot[0], spot[1], spot[2], Level.FLOOR_Y + 1.4)
	add_child(dev)
	return dev


## Снимок точки осмотра: на одном из них проявляется «он» — вплотную к объективу.
## Он стоит ровно один кадр — тот, что попадает на снимок. Глазами его не увидеть.
func take_photo(spot: TaskDevice) -> void:
	var reveal := spot.index == _photo_reveal and not stalker.visible
	if reveal:
		var pos := player.global_position + player.forward_flat() * 1.2  # вплотную к объективу
		pos.y = Level.FLOOR_Y
		reveal = level.is_walkable(pos)
		if reveal:
			stalker.appear(pos, "photo", 1.0)
	var img: Image
	if DisplayServer.get_name() != "headless":
		var hud_visible := hud.visible
		hud.hide()
		await RenderingServer.frame_post_draw
		img = get_viewport().get_texture().get_image()
		hud.visible = hud_visible
	if reveal:
		stalker.hide_now()
	hud.camera_flash()
	Game.play_ui(Sfx.click(), 0.0)
	Game.make_noise(player.global_position, 8.0)
	if img != null and not img.is_empty():
		hud.show_photo(img)
	if reveal:
		Game.add_fear(20.0)
		Game.play_ui(Sfx.sting(), -6.0)
		Game.say(tr("На снимке... кто-то стоит. Прямо передо мной. Там, где никого нет."), Game.THOUGHT, 5.0)


## Вода в затопленной штольне замедляет и хлюпает.
var _loc_t := 0.0


## Табличка «где я» в интерфейсе.
func _location_text() -> String:
	var p := player.global_position
	if p.z > -29.99 and p.y < Level.FLOOR_Y + 4.0:
		if p.z > Concourse.BOTTOM:
			return tr("ПУТЬ 02")
		return tr("ЭСКАЛАТОР") if p.z > Concourse.TOP else tr("ВЕСТИБЮЛЬ")
	if p.y > Level.ROOM_Y - 2.0:
		return tr("ДЕЖУРКА")
	if p.y > Level.FLOOR_Y + 4.0:
		return tr("ШАХТА № 3 · %d М") % int(Level.ROOM_Y - p.y)
	if level.lower.contains(p):
		return tr("СТАРАЯ ЛИНИЯ")
	if level.lower.in_passage(p):
		return tr("ПРОЛОМ")
	if p.z > Level.TUN_Z0:
		return tr("СТАНЦИЯ «ПРОЛЕТАРСКАЯ»")
	var seg := level._segment_index(p)
	if seg > 0 and seg <= Level.BRANCHES.size():
		return str(Level.BRANCHES[seg - 1]["name"])
	var pk := int(round((Level.TUN_Z0 - p.z) / Level.PICKET_STEP))
	return tr("ТОННЕЛЬ · ПК %d") % pk if pk > 0 else tr("ТОННЕЛЬ")


## Воздух и свет от генератора. Работает — вентиляция гонит воздух в тоннель и горят лампы
## (в том числе протянутые в старую линию). Заглох — в тоннеле становится душно, а в старой линии темно.
## В старой линии своей вентиляции нет: воздух уходит всегда, без генератора — вдвое быстрее.
const AIR_TUNNEL_ON := 8.0       # в тоннеле с генератором — продувает
const AIR_TUNNEL_OFF := -0.55    # без него — три минуты до удушья
const AIR_OLD_ON := -0.3         # старая линия с генератором (тянет из пролома)
const AIR_OLD_OFF := -0.7
var _breath_t := 0.0
var _lamps_power := true


func _update_air(delta: float) -> void:
	var p := player.global_position
	var lower := level.lower
	var on := level.power_on
	if on != _lamps_power:
		_lamps_power = on
		lower.set_lamps_powered(on)
	var rate := 25.0
	if p.y < Level.FLOOR_Y + 5.0:
		if p.z > Level.TUN_Z0:
			rate = 12.0  # Вестибюль выходит к поверхности через вентиляционные шахты.
		elif lower.contains(p) or lower.in_passage(p):
			rate = AIR_OLD_ON if on else AIR_OLD_OFF
		else:
			rate = AIR_TUNNEL_ON if on else AIR_TUNNEL_OFF
			if collapsing:
				rate = 4.0
			elif Game.day == Game.LAST_DAY and not on:
				# Полный путь пешком с запасом на остановки. У двери уже тянет воздухом с платформы.
				rate = 4.0 if p.z < Level.GRATE_Z else -0.14
	if player.climbing:
		rate = maxf(rate, 4.0)  # в шахте тянет сквозняком
	player.air = clampf(player.air + rate * delta, 0.0, Player.AIR_MAX)
	if player.air < 45.0 and rate < 0.0:
		Game.say_once("air_low_%d" % Game.day, tr("Душно... Воздух тяжёлый. Генератор не гонит вентиляцию — или я слишком глубоко."), Game.THOUGHT, 4.5)
	if player.air < 30.0:
		_breath_t -= delta
		if _breath_t <= 0.0:
			_breath_t = lerpf(1.2, 3.0, player.air / 30.0)
			Game.play_ui(Sfx.gasp(), -14.0 + (30.0 - player.air) * 0.3)
	if player.air < 12.0 and not _smoke:
		player.health -= delta * lerpf(6.0, 1.5, player.air / 12.0)
		player._hurt_wait = 6.0
		if player.health <= 0.0:
			player.health = 0.0
			fail_day(tr("Воздух кончился. Перед глазами поплыло, и ты осел на рельсы."))


func _update_water() -> void:
	# Бегство из рушащегося тоннеля: до станции далеко — адреналин гонит вдвое быстрее.
	var slow := 1.8 if collapsing else 1.0
	if pump != null and is_instance_valid(pump) and pump.water_level > 0.05:
		var o := Level.branch_origin(FLOOD_BRANCH)
		var axis := Level.branch_dir(FLOOD_BRANCH)
		var rel := player.global_position - o
		var along := rel.dot(axis)
		var lateral := absf(rel.dot(Vector3(-axis.z, 0.0, axis.x)))
		if along > FLOOD_FROM and lateral < 2.2 and player.global_position.y < Level.FLOOR_Y + 2.0:
			slow = lerpf(1.0, 0.5, pump.water_level)
			Game.say_once("water", tr("Вода по колено. Ледяная. И каждый шаг — на весь тоннель."), Game.THOUGHT, 3.5)
	player.speed_mult = slow


## Открытые сегодня участки сети: [tunnel, от, до] (у основного тоннеля along = z, идёт вглубь — убывает).
func _open_runs(min_depth: float) -> Array:
	var runs: Array = []
	var deep := maxf(day_limit() + 3.0, Level.GRATE_Z + 3.0)
	var near := Level.TUN_Z0 - min_depth
	if deep < near:
		runs.append([-1, near, deep])
	for i in Level.BRANCHES.size():
		var length := float(Level.BRANCHES[i]["length"])
		if _reachable(i, length):
			runs.append([i, Level.JUNCTION_BRANCH + 2.0, length - 2.0])
	return runs


func _run_point(run: Array, u: float, lateral: float) -> Vector3:
	var t: int = run[0]
	var along: float = float(run[1]) - u if t < 0 else float(run[1]) + u
	return level.floor_point(t, along, lateral)


## Случайная точка в открытом сегодня проходе, не ближе min_depth метров от станции.
func _random_floor_spot(min_depth: float) -> Vector3:
	var spots := _spread_spots(1, min_depth, true)
	return spots[0] if not spots.is_empty() else Vector3(Level.TUN_CX + 1.0, Level.FLOOR_Y, -95.0)


## n точек, разложенных по всей открытой сети равномерно (по одной на каждый n-й отрезок пути) —
## так расходники есть и у станции, и в самой глубине.
func _spread_spots(n: int, min_depth: float, random := false) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var runs := _open_runs(min_depth)
	var total := 0.0
	for r in runs:
		total += absf(float(r[2]) - float(r[1]))
	if total <= 0.0 or n <= 0:
		return out
	for k in n:
		var u := randf() * total if random else (k + randf_range(0.15, 0.85)) / float(n) * total
		for r in runs:
			var len_r := absf(float(r[2]) - float(r[1]))
			if u <= len_r:
				out.append(_run_point(r, u, randf_range(-1.1, 1.1)))
				break
			u -= len_r
	return out


## Бюджет смены — по длине открытой сегодня сети: сколько идти (а значит, сколько гореть дизелю и фонарю),
## сколько существ и сколько всего разложить, чтобы хватало чуть с запасом.
const OLD_BRANCHES := [[-132.5, 64.5, 2], [-215.0, 78.5, 3], [-275.0, 56.0, 4]]  # z, длина, с какой смены


func _make_budget(d: int) -> Dictionary:
	var lim := day_limit()
	var trunk := Level.TUN_Z0 - maxf(lim, Level.GRATE_Z - 45.0)
	var branches := 0.0
	for i in Level.BRANCHES.size():
		if _reachable(i, 0.0):
			branches += float(Level.BRANCHES[i]["length"])
	var reach := trunk + branches
	var old_lim: float = OLD_DAY_LIMIT_Z[clampi(d, 0, OLD_DAY_LIMIT_Z.size() - 1)]
	var old_reach := Level.TUN_Z0 - maxf(old_lim, -368.0)
	for ob in OLD_BRANCHES:
		if d >= int(ob[2]) and float(ob[0]) > old_lim:
			old_reach += float(ob[1])
	var f := clampf(sqrt(reach / maxf(old_reach, 60.0)), 1.0, 3.5)
	# Ожидаемая длина смены: дважды пройти основной тоннель и обойти штольни — часть пути бегом.
	var shift := 240.0 + (trunk * 2.0 + branches * 1.2) / Player.WALK_SPEED * 0.7
	var b := {"reach": reach, "f": f, "shift": shift}
	# Дизель: главный горит всю смену; резервные — подмога на половину их бака. Канистра — 55 %.
	# Всё — впритык: без запаса. Кто тратит лишнее (гоняет дизель вхолостую, жжёт фонарь), тому не хватит.
	var need := shift / Generator.BURN_TIME * 100.0
	var reserve := 0.0
	for g in reserves:
		reserve += 20.0
	b["canisters"] = 0 if d == Game.LAST_DAY or d < 1 else maxi(0, ceili((need - float(GEN_FUEL[d]) - reserve) / 55.0))
	# Батарейки: фонарь садится за 5 минут; почти половину смены выручает ручка динамо и лампы.
	var drain := 1.0 + (mini(d, Game.FINAL_DAY) - 1) * 0.15
	b["batteries"] = Player.MAX_BATTERIES if d == Game.LAST_DAY - 1 else maxi(1, int(shift * drain / 300.0 * 0.35))
	# Патроны — только по сюжету: в оружейном ящике и то, что собираешь в шестую смену на седьмую.
	b["ammo"] = AMMO_BOXES_PER_DAY[d] if d == Game.LAST_DAY - 1 else 0
	b["bolts"] = int(BOLT_BOXES * f)
	b["creatures"] = int(round(CREATURES_PER_DAY[d] * f))
	b["biters"] = int(round(BITERS_AT_START * f)) if d == Game.LAST_DAY else 0
	b["medkits"] = int(reach / 1400.0) if d >= 3 else 0
	b["webs"] = int(round(WEBS_PER_DAY[mini(d, WEBS_PER_DAY.size() - 1)] * minf(f, 2.5)))
	return b


## Визуальный стиль: чуть пониженное разрешение, жёсткий контраст, плёночное зерно (под интерфейсом).
## Яркость и зерно берутся из настроек. Общий для игры и главного меню.
static func add_postfx(parent: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	parent.add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = POSTFX_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	layer.add_child(rect)
	Settings.bind_postfx(rect, mat)


const POSTFX_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float pixel_size = 2.0;
uniform float grain = 0.035;
uniform float aberration = 0.35;
uniform float brightness = 1.0;
void fragment() {
	// На высоких настройках читаем исходный кадр без пикселизации и сдвига каналов.
	vec3 c;
	if (pixel_size > 1.0) {
		vec2 px = SCREEN_PIXEL_SIZE * pixel_size;
		vec2 uv = (floor(SCREEN_UV / px) + 0.5) * px;
		vec2 off = vec2(aberration * px.x, 0.0) * (length(SCREEN_UV - 0.5) * 2.0);
		c = vec3(texture(screen_tex, uv + off).r, texture(screen_tex, uv).g, texture(screen_tex, uv - off).b);
	} else {
		c = texture(screen_tex, SCREEN_UV).rgb;
	}
	c *= brightness;
	// Жёсткий контраст, холодно-зелёные тени, тёплые светлые места.
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, 0.78);
	c = pow(max(c, vec3(0.0)), vec3(1.15)) * 1.12;
	c = mix(c * vec3(0.86, 0.96, 0.92), c * vec3(1.07, 1.0, 0.9), smoothstep(0.08, 0.6, l));
	// Мягкое плёночное зерно на каждом экранном пикселе — меняется каждый кадр, сетки не образует.
	float n = fract(sin(dot(FRAGCOORD.xy + fract(TIME * 7.13) * 431.0, vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * grain * (1.0 - l * 0.6);
	// Виньетка.
	// Границы smoothstep обязаны идти по возрастанию: перевёрнутые дают в WebGL ноль — чёрный экран.
	float v = 1.0 - smoothstep(0.35, 0.95, length(SCREEN_UV - 0.5));
	COLOR = vec4(clamp(c * mix(0.75, 1.0, v), 0.0, 1.0), 1.0);
}
"""


## Прогон для CI (godot --headless -- --smoke): все дни, предметы, лестница, события и финал
## должны отработать без ошибок скрипта.
func _count_pickups(kind: String) -> int:
	var n := 0
	for node in get_tree().get_nodes_in_group("day_objects"):
		var p := node as Pickup
		if p and p.kind == kind and not p.is_queued_for_deletion():
			n += 1
	return n


func _smoke_final(branch: String, actions: Array) -> void:
	for i in 200:
		if curtain:
			break
		await get_tree().create_timer(.1).timeout
	if not curtain or curtain.branch != branch or not curtain.player.camera.current:
		print("SMOKE FAIL: ", branch)
		_smoke_bad = true
		return
	await get_tree().create_timer(2.0).timeout
	for id in actions:
		curtain._use(id)
		await get_tree().process_frame
	await get_tree().create_timer(5.2).timeout
	if not Game.ended or curtain:
		print("SMOKE FAIL: ", branch, " exit")
		_smoke_bad = true


func _smoke_test() -> void:
	state = "playing"
	hud.set_ingame(true)
	for d in range(1, Game.LAST_DAY + 1):
		start_day(d)
		await get_tree().create_timer(5.5).timeout
		hatch.hold_interact(player, 2.0)
		if hatch.is_open != (d == 4 or d > Game.FINAL_DAY):
			_smoke_bad = true
			print("SMOKE FAIL: доступ к люку в смену ", d, " — текущая ", Game.day, ", рация ", player.has_radio, ", задание ", Game.has_open_task("radio"))
		if d == Game.LAST_DAY and Level.TUN_Z0 - Level.GRATE_Z != 4.0 * Level.FLOOR_DISTANCE:
			_smoke_bad = true
			print("SMOKE FAIL: длина последнего перегона")
		if d == 1:
			var key := signal_story.key
			key.interact(player)
			key._gap = 0.3
			key.interact(player)
			key._gap = 0.72
			key.interact(player)
			if not Game.knock.is_equal_approx(Vector2(0.3, 0.72)) or Game.has_open_task("knock"):
				_smoke_bad = true
				print("SMOKE FAIL: ритм путевого ключа")
		radio.interact(player)
		player.hold("radio")
		player.use_item()
		hatch.hold_interact(player, 2.0)
		hatch.interact(player)
		await get_tree().create_timer(0.5).timeout
		player.stop_climb(Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, -140.0))
		for ev in ["footsteps", "sighting", "behind", "lamps", "whisper", "regrow", "interfere", "crawler", "hunt", "swarm",
				"masha", "double", "silence", "picket", "name"]:
			director._run(ev)
		# Дрезина: встать, качнуть рычаг, проехать, сойти.
		var before_ride := player.global_position
		trolley.interact(player)
		trolley.pump(1.0, -1.0, 1.0, true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var rode: bool = player.riding == trolley and trolley.position.z < Trolley.HOME_Z
		trolley.speed = 0.0
		trolley.interact(player)
		if not rode or player.riding != null:
			print("SMOKE FAIL: дрезина — ехал %s, сошёл %s" % [rode, player.riding == null])
			_smoke_bad = true
		player.global_position = before_ride
		dread._duty_prints()
		dread._update_duty(20.0)
		# Страх между событиями: признаки всех уровней, кривая с пиком, потайная штольня, ложь схемы.
		if d >= 2:
			for lv in 3:
				for k in 10:
					dread._sign(lv, false)
			dread._on_step()
			dread._extra_step = true
			dread._step_wait = 0.01
			dread._update_steps(0.1)
			dread._set_phase("build", 0.5)
			dread._false = false
			dread._update_curve(1.0, false)
			level.set_hidden_open(true)
			refresh_map()
			level.set_hidden_open(false)
			refresh_map()
			hud.set_map_fake({"z": -200.0, "side": 1, "name": "ШТОЛЬНЯ 9"})
			hud.set_map_fake({})
		if PHONE_CALLS.has(d):
			phone.ring(PHONE_CALLS[d])
			phone.interact(player)
			phone.interact(player)
		# Генератор: запуск (со второй попытки, если чихнул), заправка, остановка.
		generator.hold_interact(player, 2.0)
		generator.hold_interact(player, 2.0)
		generator.hold_cancel()
		if generator.fuel < 85:
			player.canisters = 1
			generator.hold_interact(player, 2.5)
			generator.hold_cancel()
		generator.hold_interact(player, 1.1)
		generator.hold_cancel()
		# Шкаф: спрятаться, задержать дыхание, выйти.
		var cab: Hideout = get_tree().get_nodes_in_group("hideouts")[1]
		cab.interact(player)
		Input.action_press("jump")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release("jump")
		cab.interact(player)
		Input.action_press("crouch")
		await get_tree().physics_frame
		Input.action_release("crouch")
		Game.make_noise(player.global_position, 50.0)
		player.fuses = 1
		player.relays = 3
		player.throw_bolt()
		for n in get_tree().get_nodes_in_group("day_objects"):
			var dev := n as TaskDevice
			if dev:
				dev.hold_interact(player, 1.0)
				generator.stall()
				dev.hold_interact(player, 5.0)
		await get_tree().create_timer(0.3).timeout
		generator.hold_interact(player, 2.0)
		generator.hold_cancel()
		# Ручка динамо: заряд растёт, задача первой смены засчитывается.
		player.battery = 10.0
		Input.action_press("crank")
		await get_tree().create_timer(2.2 if d == 1 else 1.0).timeout
		Input.action_release("crank")
		await get_tree().process_frame
		var door0: RoomDoor = _door_of.get(level.story_rooms[0], doors[0])
		door0.set_open(true)
		door0.slam()
		door0.interact(player)
		player.hold("radio")
		dispatcher.radio_pressed(d)
		player.batteries = 1
		player.hold("battery")
		player.use_item()
		player.filters = 3
		player.hold("filter")
		for v in vents:
			v.hold_interact(player, 2.5)
		for n in get_tree().get_nodes_in_group("webs"):
			var web := n as Web
			if web:
				web.burn(2.0)
		if d == 1 and not Game.all_done():
			_smoke_bad = true
			print("SMOKE FAIL: первый обход — ", Game.remaining_text())
		for c in crates:
			c.interact(player)
		player.cycle(1)
		player.cycle(-1)
		player.hold("")
		player.toggle_light()
		player.toggle_light()
		Input.action_press("jump")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release("jump")
		dispatcher.random_call(d)
		dispatcher.speak(dispatcher.closing_ids(d))
		for n in get_tree().get_nodes_in_group("day_objects"):
			var note := n as Note
			if note:
				note.interact(player)
				hud.close_note()
			var pickup := n as Pickup
			if pickup:
				pickup.interact(player)
		for i in 30:
			_update_water()
		player.hold("map")
		await get_tree().process_frame
		player.hold("pistol")
		player.use_item()
		for n in get_tree().get_nodes_in_group("creatures"):
			var cr := n as Crawler
			if cr:
				cr.hit()
				cr.hit()
				cr.hit()
		for n in get_tree().get_nodes_in_group("biters"):
			(n as Biter).hit()
		player.take_damage(10.0)
		(_door_of.get(level.story_rooms[0], doors[0]) as RoomDoor).interact(player)
		player.global_position = level.rooms[level.story_rooms[0]]["center"] + Vector3(0, 0.1, 0)
		await get_tree().physics_frame
		cart.interact(player)
		cart.hold_interact(player, 200.0)
		if d != Game.LAST_DAY - 1:
			journal.interact(player)  # в шестую смену журнал закрыл бы смену — это проверяется ниже
		await get_tree().create_timer(1.5).timeout
		stalker.hide_now()
	# Снабжение: купить расходники и снаряжение, отложить на операцию.
	start_day(3)
	await get_tree().create_timer(5.5).timeout
	Meta.earn(3000, "смоук")
	var money_before := Meta.money
	hud.open_shop(player)
	await get_tree().process_frame
	for id in Meta.SUPPLIES:
		hud._shop._buy_supply(id)
	for id in Meta.UPGRADES:
		hud._shop._buy_upgrade(id)
	hud._shop._save(100)
	Meta.save_for_operation(100000)
	if Meta.sent_this_shift > Meta.OPERATION_PER_SHIFT:
		print("SMOKE FAIL: перевод на операцию больше лимита за смену")
	hud.close_shop()
	await get_tree().create_timer(0.5).timeout
	var shop_ok := Meta.money < money_before and Meta.level("boots") > 0 and not player.input_locked
	if not shop_ok:
		print("SMOKE FAIL: снабжение")
	# Воздух: без генератора в тоннеле убывает, с ним — продувает; в старой линии убывает всегда.
	player.global_position = Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, -70.0)
	generator.stall()
	player.air = 50.0
	await get_tree().create_timer(1.0).timeout
	var air_ok := player.air < 50.0
	generator.run()
	await get_tree().create_timer(1.0).timeout
	air_ok = air_ok and player.air > 50.0
	if not air_ok:
		print("SMOKE FAIL: воздух от генератора")
	# Хоррор: чужая запись в дневнике и волна темноты.
	horror._foreign_left = 1
	horror._foreign_t = 0.0
	horror._update_foreign(0.1)
	var h_ok: bool = not Game.diary.is_empty() and Game.diary[-1].size() > 3 and bool(Game.diary[-1][3])
	player.global_position = Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, -70.0)
	h_ok = h_ok and level.dark_wave(player.global_position, -1.0) != Vector3.INF
	if not h_ok:
		print("SMOKE FAIL: чужая запись или волна темноты")
	air_ok = air_ok and h_ok
	shop_ok = shop_ok and air_ok
	# Старая линия в третью смену: спуск, находка, платформа; провал — линия та же и вещмешок на месте;
	# вынес находки наверх — заплатили.
	start_day(3)
	await get_tree().create_timer(5.5).timeout
	var lower := level.lower
	var seed_before := _lower_seed
	var low_ok := lower.cells.size() >= LOWER_CELLS[3]
	# Пройти пешком: из тоннеля перед проломом — прямо в старую линию.
	player.global_position = LowerLine.MOUTH + Vector3(-0.5, 0.1, 0)
	player.rotation.y = -PI / 2  # лицом к +X, в пролом
	await get_tree().physics_frame
	Input.action_press("move_forward")
	await get_tree().create_timer(5.0).timeout
	Input.action_release("move_forward")
	await get_tree().create_timer(0.3).timeout
	var walked := lower.contains(player.global_position)
	if not walked:
		print("SMOKE FAIL: через пролом не пройти — застрял в ", player.global_position)
	low_ok = low_ok and walked and not Game.has_open_task("descend")
	director._lower_t = 0.0
	player.hold("map")
	await get_tree().create_timer(1.0).timeout
	var relic := _first_pickup("relic")
	var relics_before := _count_pickups("relic")
	low_ok = low_ok and relic != null
	if relic:
		relic.interact(player)
	var carried := player.loot
	# Слушатель: тихий звук — насторожился, второй — бросился; громкий — сразу.
	var lis := spawn_listener(lower.center(lower.goal))
	await get_tree().physics_frame
	Game.make_noise(lis.global_position + Vector3(2, 0, 0), Player.NOISE_WALK)
	var lis_ok := lis.state == "alert"
	Game.make_noise(lis.global_position + Vector3(2, 0, 0), Player.NOISE_WALK)
	lis_ok = lis_ok and lis.state == "charge"
	lis.state = "listen"
	Game.make_noise(lis.global_position + Vector3(2, 0, 0), Player.NOISE_RUN)
	lis_ok = lis_ok and lis.state == "charge"
	lis.queue_free()
	await get_tree().process_frame
	# Подражатель: зовёт из тупика; пришёл на голос — засада.
	if director._start_mimic(99):
		var before := get_tree().get_nodes_in_group("creatures").size()
		director._lower_events(0.1)
		player.global_position = lower.center(director._mimic) + Vector3(0, 0.1, 0)
		await get_tree().physics_frame
		director._lower_events(0.1)
		await get_tree().process_frame
		lis_ok = lis_ok and director._mimic.x < 0 and get_tree().get_nodes_in_group("creatures").size() > before
	else:
		print("SMOKE note: подражателю негде звать в этой раскладке")
	if not lis_ok:
		print("SMOKE FAIL: слушатель или подражатель")
	player.global_position = lower.center(lower.goal) + Vector3(0, 0.1, 0)
	await get_tree().create_timer(0.5).timeout
	low_ok = low_ok and carried > 0 and not Game.has_open_task("platform")
	signal_story.door.interact(player)
	await get_tree().create_timer(2.1).timeout
	signal_story.door.interact(player)
	if not Game.answered_door or Game.has_open_task("door"):
		print("SMOKE FAIL: четвёртый удар")
		low_ok = false
	fail_day("смоук")
	await get_tree().create_timer(10.5).timeout
	if not Game.answered_door or Game.has_open_task("door") or signal_story.phase != SignalStory.Phase.DONE:
		print("SMOKE FAIL: потерян ответ у двери после провала")
		low_ok = false
	var bag := _first_pickup("bag")
	if _count_pickups("relic") != relics_before - 1:
		print("SMOKE FAIL: подобранная находка появилась снова после провала")
		low_ok = false
	low_ok = low_ok and _lower_seed == seed_before and player.loot == 0 and bag != null and bag.amount == carried
	if bag:
		bag.interact(player)
	player.global_position = lower.center(LowerLine.ENTRY) + Vector3(0, 0.1, 0)
	await get_tree().create_timer(0.5).timeout
	var money_low := Meta.money  # уже после «вошёл в старую линию» (за поручение тоже платят)
	player.global_position = LowerLine.MOUTH + Vector3(0, 0.1, 0)
	await get_tree().create_timer(0.5).timeout
	low_ok = low_ok and Meta.money == money_low + carried and player.loot == 0 and not busy
	# Второе решение проверяем в новой смене. Повтор после провала сохраняет первое.
	start_day(3)
	await get_tree().create_timer(5.5).timeout
	lower = level.lower
	player.global_position = lower.center(lower.goal) + Vector3.UP * 0.05
	signal_story.door.interact(player)
	await get_tree().create_timer(2.1).timeout
	player.global_position = lower.center(LowerLine.ENTRY)
	await get_tree().process_frame
	await get_tree().process_frame
	if Game.answered_door or Game.has_open_task("door"):
		print("SMOKE FAIL: отойти от двери молча")
		low_ok = false
	start_day(4)
	await get_tree().create_timer(5.5).timeout
	low_ok = low_ok and _first_pickup("token") != null and lower.contains(_first_pickup("token").global_position)
	# Служебка: без ключа заперто, ключ — не внутри, с ключом открывается, внутри аптечка.
	var door: StoreDoor = null
	for n in get_tree().get_nodes_in_group("day_objects"):
		if n is StoreDoor and not n.is_queued_for_deletion():
			door = n
			break
	var store_ok := door != null and not lower.locked.is_empty()
	if door:
		door.interact(player)
		store_ok = store_ok and not door.opened
		var key := _first_pickup("key")
		store_ok = store_ok and key != null and not lower.locked.has(lower.cell_of(key.global_position))
		if key:
			key.interact(player)
		door.interact(player)
		store_ok = store_ok and door.opened and _first_pickup("medkit") != null
	if not store_ok:
		print("SMOKE FAIL: служебка")
	low_ok = low_ok and store_ok
	# Пятая смена внизу: обвал не отрезает линию, «Другой» спускается, шкаф спасает и внизу.
	start_day(5)
	await get_tree().create_timer(5.5).timeout
	player.global_position = lower.center(LowerLine.ENTRY) + Vector3(0, 0.1, 0)
	await get_tree().create_timer(1.0).timeout
	var deep_ok := false
	var lower_cabs: Array = get_tree().get_nodes_in_group("hideouts").filter(func(h): return lower.contains(h.global_position))
	var links_before := 0
	for c in lower.cells:
		links_before += (lower.cells[c]["links"] as Array).size()
	if director.start_collapse():
		await get_tree().create_timer(Director.COLLAPSE_WARN + 0.5).timeout
		var links_after := 0
		for c in lower.cells:
			links_after += (lower.cells[c]["links"] as Array).size()
		var all_reach := true
		for c in lower.cells:
			all_reach = all_reach and lower._path(LowerLine.ENTRY, c).size() > 0
		deep_ok = links_after == links_before - 2 and all_reach
	else:
		deep_ok = true
		print("SMOKE note: обвалу негде случиться в этой раскладке")
	for n in get_tree().get_nodes_in_group("creatures"):
		if n is Listener or n is Crawler:
			n.queue_free()
	deep_ok = deep_ok and lower_cabs.size() > 0 and director.lower_hunt()
	await get_tree().create_timer(4.5).timeout
	deep_ok = deep_ok and stalker.visible and lower.contains(stalker.global_position)
	if not lower_cabs.is_empty():
		var cab_low: Hideout = lower_cabs[0]
		player.global_position = cab_low.global_position + Vector3(0, 0.1, 0)
		cab_low.interact(player)
		stalker.global_position = player.global_position + Vector3(0.0, -0.1, 0.0) + cab_low.global_transform.basis.z * 2.0
		await get_tree().create_timer(Stalker.HIDE_VANISH + 1.5).timeout
		deep_ok = deep_ok and player.hiding and not stalker.visible and not busy
		cab_low.interact(player)
	if not deep_ok:
		print("SMOKE FAIL: обвал или «Другой» в старой линии — шкафов %d, охота %s" % [lower_cabs.size(), stalker.visible])
	low_ok = low_ok and deep_ok
	start_day(2)
	await get_tree().create_timer(5.5).timeout
	low_ok = low_ok and lower.cells.is_empty()
	if not low_ok:
		print("SMOKE FAIL: старая линия")
	# Провал смены: начинается заново уже внизу, с рацией.
	start_day(3)
	await get_tree().create_timer(5.5).timeout
	fail_day("смоук")
	await get_tree().create_timer(10.5).timeout
	var retry_ok := player.global_position.y < Level.FLOOR_Y + 5.0 and player.has_radio and player.has_pistol and not busy
	# Охота: спрятался в шкаф — «Другой» постоит и уйдёт.
	# Берём шкаф на станции, чтобы случайное событие в тоннеле не начало вторую охоту.
	var hide_cab: Hideout = get_tree().get_first_node_in_group("hideouts")
	player.global_position = hide_cab.global_position + Vector3(0, 0.1, 0)
	hide_cab.interact(player)
	Game.habit = {"hide": 0, "light": 0}
	stalker.hunt(player.global_position + Vector3(0, 0, -10.0), 3)
	await get_tree().create_timer(Stalker.HIDE_VANISH + 1.5).timeout
	var hide_ok := player.hiding and not stalker.visible
	# Он учится: после двух отсидок подходит к дверце и слушает. Дышишь — вырвет дверцу.
	Game.habit["hide"] = Stalker.LEARN_HIDE
	stalker.hunt(player.global_position + hide_cab.global_transform.basis.z * 1.5, 3)
	await get_tree().create_timer(Stalker.LISTEN_TOLERANCE + 1.0).timeout
	var learn_ok := not player.hiding and player.health < 100.0
	if not learn_ok:
		print("SMOKE FAIL: «Другой» не нашёл в шкафу того, кто дышит")
	hide_ok = hide_ok and learn_ok
	stalker.hide_now()
	player.health = 100.0
	Game.habit = {"hide": 0, "light": 0}
	if player.hiding:
		hide_cab.interact(player)
	if not (retry_ok and hide_ok):
		print("SMOKE FAIL: провал смены внизу — %s, шкаф от «Другого» — %s" % [retry_ok, hide_ok])
	start_day(Game.FINAL_DAY)
	await get_tree().create_timer(5.5).timeout
	player.global_position = Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, Level.GRATE_Z + 2.0)
	await get_tree().create_timer(1.0).timeout
	player.global_position = Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, Level.GRATE_Z - 28.0)
	await get_tree().create_timer(1.5).timeout
	# Концовка 1: доклад, подмена в квартире.
	dispatcher.radio_pressed(5)
	if not _reported:
		print("SMOKE FAIL: доклад при обвале")
		_smoke_bad = true
	player.global_position = Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, -45.0)
	await get_tree().create_timer(1.7).timeout
	if not hatch.is_open or not collapsing or not _post._replied:
		print("SMOKE FAIL: нет предупреждения у поста")
		_smoke_bad = true
	player.global_position = Vector3(0, Level.FLOOR_Y + 0.1, -36.0)
	await _smoke_final("report", ["shoulder"])
	# Генерация сети: на разных зёрнах — длина, штольни, сюжетные комнаты на своих глубинах, генераторные.
	var net_ok := true
	for k in 12:
		_build_network(3646984736 if k == 0 else 1000 + k * 7919)
		for spot in WEB_SPOTS:
			if spot[0] == -1 and absf(spot[1] - Trolley.HOME_Z) <= 4.0:
				print("SMOKE FAIL: паутина перекрыла стоянку дрезины")
				net_ok = false
		var prim := 0
		for b in Level.BRANCHES:
			if int(b["parent"]) < 0:
				prim += 1
			var e: Vector3 = (b["origin"] as Vector3) + (b["dir"] as Vector3) * float(b["length"])
			if LowerLine.footprint().has_point(Vector2(e.x, e.z)):
				net_ok = false
		var trunk := Level.TUN_Z0 - Level.GRATE_Z
		var stories := {}
		for r in level.story_rooms:
			stories[r] = true
		var z0: float = (level.rooms[level.story_rooms[0]]["center"] as Vector3).z
		var good := prim >= 6 and trunk >= Level.TRUNK_LEN.x and trunk <= Level.TRUNK_LEN.y and stories.size() == 6 and level.gen_rooms.size() >= 3 \
			and z0 > float(DAY_LIMIT_Z[1]) and reserves.size() == level.gen_rooms.size() and VENT_SPOTS.size() >= 3 and WEB_SPOTS.size() >= 4
		if not good:
			print("SMOKE FAIL: сеть %d — штолен %d, длина %d, сюжетных комнат %d, генераторных %d, вентблоков %d" % [k, prim, trunk,
				stories.size(), level.gen_rooms.size(), VENT_SPOTS.size()])
		net_ok = net_ok and good
	var ok := Game.ended and retry_ok and hide_ok and shop_ok and low_ok and lis_ok and net_ok and not _smoke_bad
	# Концовка 3: все записки, засов решётки изнутри.
	start_day(5)
	await get_tree().create_timer(5.5).timeout
	player.global_position = Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, Level.GRATE_Z - 28.0)
	await get_tree().create_timer(1.0).timeout
	for i in 9:
		Game.notes_read["n%d" % (i + 1)] = true
	player.global_position = Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, Level.GRATE_Z - 2.0)
	await get_tree().physics_frame
	for n in get_tree().get_nodes_in_group("day_objects"):
		var lock := n as GrateLock
		if lock:
			lock.get_prompt(player)
			lock.interact(player)
	await _smoke_final("seal", ["key"])
	ok = ok and Game.ended
	# Концовка 2: не доложил, поднялся наверх → шестая смена (телефон и глазок) → седьмая (вагон метро).
	start_day(5)
	await get_tree().create_timer(5.5).timeout
	player.global_position = Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, Level.GRATE_Z - 28.0)
	await get_tree().create_timer(1.0).timeout
	player.global_position = SPAWN
	await get_tree().create_timer(14.0).timeout
	ok = ok and Game.day == Game.LAST_DAY - 1 and not Game.ended
	await get_tree().create_timer(5.5).timeout
	for n in get_tree().get_nodes_in_group("day_objects"):
		var pickup := n as Pickup
		if pickup:
			pickup.interact(player)
	for c in crates:
		c.interact(player)
	player.global_position = SPAWN
	phone.interact(player)
	signal_story.door.interact(player)
	await get_tree().create_timer(5.4).timeout
	if not player.camera.current or player.input_locked:
		print("SMOKE FAIL: камера после глазка")
		ok = false
	if not Game.all_done():
		print("SMOKE FAIL: шестая смена ", Game.remaining_text())
		ok = false
	journal.get_prompt(player)
	journal.interact(player)
	await get_tree().create_timer(8.0).timeout
	ok = ok and Game.day == Game.LAST_DAY and player.has_pistol and player.ammo > 0
	await get_tree().create_timer(1.0).timeout
	journal.interact(player)
	for ev in ["swarm", "hunt", "crawler"]:
		player.global_position = Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, -200.0)
		director._run(ev)
	await get_tree().create_timer(2.0).timeout
	player.hold("pistol")
	player.use_item()
	stalker.hide_now()
	player.global_position = Vector3(Level.TUN_CX, Level.FLOOR_Y + 0.1, METRO_CAR_Z + MetroCar.CAR_LEN / 2.0 + 1.5)
	await get_tree().physics_frame
	for n in get_tree().get_nodes_in_group("day_objects"):
		var car := n as MetroCar
		if car:
			car.get_prompt(player)
			car.interact(player)
	await _smoke_final("train", ["book","stop"])
	ok = ok and Game.ended
	# Четвёртый исход: не открывать дверь и не садиться в вагон.
	Game.answered_door = true
	start_day(7)
	await get_tree().create_timer(5.5).timeout
	player.global_position = signal_story.door.global_position + signal_story.door.basis.z * 1.1 + Vector3.UP * 0.05
	player.flashlight_on = false
	Input.action_press("crouch")
	await _smoke_final("home", ["pencil","bed"])
	Input.action_release("crouch")
	Game.ended = ok and Game.ended and not _smoke_bad
	print("SMOKE ", "OK" if Game.ended else "FAIL: финал не сработал")
	# Дать аудиосерверу освободить активные потоки после выхода из сцены.
	_quit_after_audio(get_tree(), 0 if Game.ended else 1)
	queue_free()


static func _quit_after_audio(tree: SceneTree, result: int) -> void:
	# Звуки интерфейса принадлежат автозагрузке и переживают удаление сцены.
	# При --fixed-fps микшер всё ещё работает в реальном времени.
	for child in tree.root.get_node("Game").get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.queue_free()
	var headless := DisplayServer.get_name() == "headless"
	var deadline := Time.get_ticks_msec() + (360 if headless else 200)
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
		if headless:
			OS.delay_msec(15)
	tree.quit(result)
