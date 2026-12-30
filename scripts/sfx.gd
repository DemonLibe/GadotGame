class_name Sfx
extends RefCounted
## Звуки: гул тоннеля, шаги, капли, шёпот, удары. Генерируются один раз и кешируются.
## Если в sounds/ есть запись (с OpenGameArt, CC0) — играет она, иначе звук синтезируется.

const RATE := 22050
const SOUNDS := "res://sounds/"
## Записи: ключ → сколько вариантов (sounds/<ключ>.ogg или <ключ>_1.ogg … <ключ>_N.ogg;
## из нескольких при каждом проигрывании берётся случайный).
const RECORDED := {
	"drone": 1, "pad": 1, "drips": 1, "scream": 1, "hiss": 1,
	"scuttle": 4, "groan": 5, "step": 10, "creak": 3,
	"stalker_growl": 4, "stalker_roar": 2, "threat": 1,
	# Из «500 game sound effects» (CC0): вместо синтезированных.
	"clank": 4, "rung": 3, "click": 3, "gunshot": 2, "pickup": 3, "heartbeat": 1, "gasp": 1,
	"rain": 1, "wind": 1, "rumble": 3, "drip": 3, "unlock": 2, "paper": 3,
	"breath": 1, "sniff": 1, "scrape": 2, "knock": 2, "moan": 3, "eerie": 2,
}
const LOOPED := ["drone", "pad", "drips", "threat", "rain", "wind"]

static var _cache := {}


static func drone() -> AudioStream:
	return _stream("drone")


static func step() -> AudioStream:
	return _stream("step")


static func drip() -> AudioStream:
	return _stream("drip")


static func sting() -> AudioStream:
	return _stream("sting")


static func whisper() -> AudioStream:
	return _stream("whisper")


static func hum() -> AudioStream:
	return _stream("hum")


static func clank() -> AudioStream:
	return _stream("clank")


static func click() -> AudioStream:
	return _stream("click")


static func rumble() -> AudioStream:
	return _stream("rumble")


static func heartbeat() -> AudioStream:
	return _stream("heartbeat")


static func flame() -> AudioStream:
	return _stream("flame")


static func pickup() -> AudioStream:
	return _stream("pickup")


static func creak() -> AudioStream:
	return _stream("creak")


static func rung() -> AudioStream:
	return _stream("rung")


static func rain() -> AudioStream:
	return _stream("rain")


static func tick() -> AudioStream:
	return _stream("tick")


static func gunshot() -> AudioStream:
	return _stream("gunshot")


static func hiss() -> AudioStream:
	return _stream("hiss")


static func gasp() -> AudioStream:
	return _stream("gasp")


static func engine() -> AudioStream:
	return _stream("engine")


static func sparks() -> AudioStream:
	return _stream("sparks")


static func sparks_loop() -> AudioStream:
	return _stream("sparks_loop")


static func scuttle() -> AudioStream:
	return _stream("scuttle")


static func pump() -> AudioStream:
	return _stream("pump")


## Эмбиент: сквозняк в тоннеле, тёмный пэд, тревожный пэд (при сильном страхе), стон металла вдали.
static func wind() -> AudioStream:
	return _stream("wind")


static func pad() -> AudioStream:
	return _stream("pad")


static func pad_tense() -> AudioStream:
	return _stream("pad_tense")


static func groan() -> AudioStream:
	return _stream("groan")


## Крик для скримера: резкий, рваный, с перегрузом.
static func scream() -> AudioStream:
	return _stream("scream")


## Динамо налобного фонаря: треск храповика и вой маленького генератора (петля).
static func crank() -> AudioStream:
	return _stream("crank")


## Старый телефон на стене: две трели и пауза (петля 3 с).
static func phone(loop := false) -> AudioStream:
	return _stream("phone_loop" if loop else "phone")


static func radio() -> AudioStream:
	return _stream("radio")


static func radio_loop() -> AudioStream:
	return _stream("radio_loop")


## «Другой»: ворчание, пока он ищет, и рёв, когда заметил (только записью).
static func stalker_growl() -> AudioStream:
	return _stream("stalker_growl")


static func stalker_roar() -> AudioStream:
	return _stream("stalker_roar")


## Тревожная петля: «Другой» приближается.
static func threat() -> AudioStream:
	return _stream("threat")


## Капель в тоннеле — петля (только записью).
## Медленное дыхание у самого уха.
static func breath() -> AudioStream:
	return _stream("breath")


## Кто-то втягивает воздух носом — принюхивается.
static func sniff() -> AudioStream:
	return _stream("sniff")


## Когти по железу.
static func scrape() -> AudioStream:
	return _stream("scrape")


## Удар по трубе.
static func knock() -> AudioStream:
	return _stream("knock")


## Далёкий стон.
static func moan() -> AudioStream:
	return _stream("moan")


## Жуткая фоновая петля (не зациклена в файле — играть целиком).
static func eerie() -> AudioStream:
	return _stream("eerie")


## Ключ поворачивается в замке.
static func unlock() -> AudioStream:
	return _stream("unlock")


## Шелест бумаги (записки, газета).
static func paper() -> AudioStream:
	return _stream("paper")


static func drips() -> AudioStream:
	return _stream("drips")


## Музыка главного меню: вступление и петля.
static func music_intro() -> AudioStream:
	return load(SOUNDS + "music_intro.ogg")


static func music_loop() -> AudioStream:
	var m: AudioStreamOggVorbis = load(SOUNDS + "music_loop.ogg")
	m.loop = true
	return m


static func _stream(key: String) -> AudioStream:
	if _cache.has(key):
		return _cache[key]
	if RECORDED.has(key):
		_cache[key] = _recorded(key)
		return _cache[key]
	var w: AudioStreamWAV
	match key:
		"drone": w = _make_drone()
		"step": w = _make_step()
		"drip": w = _make_drip()
		"sting": w = _make_sting()
		"whisper": w = _make_whisper()
		"hum": w = _make_hum()
		"clank": w = _make_clank()
		"click": w = _make_click()
		"rumble": w = _make_rumble()
		"heartbeat": w = _make_heartbeat()
		"flame": w = _make_flame()
		"creak": w = _make_creak()
		"rung": w = _make_rung()
		"radio": w = _make_radio(0.5, false)
		"gunshot": w = _make_gunshot()
		"rain": w = _make_rain()
		"tick": w = _make_tick()
		"hiss": w = _make_hiss()
		"radio_loop": w = _make_radio(2.0, true)
		"gasp": w = _make_gasp()
		"engine": w = _make_engine()
		"sparks", "sparks_loop": w = _make_sparks(key == "sparks_loop")
		"scuttle": w = _make_scuttle()
		"pump": w = _make_pump()
		"scream": w = _make_scream()
		"wind": w = _make_wind()
		"pad": w = _make_pad([55.0, 65.5, 82.5, 110.0, 131.0], 0.25)
		"pad_tense": w = _make_pad([58.25, 77.75, 116.5, 155.5, 932.5], 0.5)
		"groan": w = _make_groan()
		"crank": w = _make_crank()
		"phone", "phone_loop": w = _make_phone(key == "phone_loop")
		_: w = _make_pickup()
	_cache[key] = w
	return w


static func _recorded(key: String) -> AudioStream:
	var n: int = RECORDED[key]
	if n == 1:
		var one: AudioStreamOggVorbis = load(SOUNDS + key + ".ogg")
		one.loop = key in LOOPED
		return one
	var r := AudioStreamRandomizer.new()
	for i in n:
		r.add_stream(-1, load(SOUNDS + "%s_%d.ogg" % [key, i + 1]))
	return r


static func _buf(seconds: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(RATE * seconds))
	return s


static func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


# Низкий гул с «дыханием» — бесшовная петля 8 секунд.
static func _make_drone() -> AudioStreamWAV:
	var s := _buf(8.0)
	var lp := 0.0
	var lp2 := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += 0.02 * (randf_range(-1.0, 1.0) - lp)
		lp2 += 0.05 * (lp - lp2)
		var v := 0.18 * sin(TAU * 41.0 * t) + 0.12 * sin(TAU * 55.0 * t + 0.5 * sin(TAU * 0.25 * t)) + lp2 * 2.5
		v *= 0.75 + 0.25 * sin(TAU * 0.125 * t)
		s[i] = v * 0.6
	return _wav(s, true)


static func _make_step() -> AudioStreamWAV:
	var s := _buf(0.22)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += 0.25 * (randf_range(-1.0, 1.0) - lp)
		s[i] = (lp * 1.6 + 0.6 * sin(TAU * 65.0 * t) * exp(-t * 40.0)) * exp(-t * 28.0) * 0.8
	return _wav(s)


static func _make_drip() -> AudioStreamWAV:
	var s := _buf(0.35)
	var phase := 0.0
	for i in s.size():
		var t := float(i) / RATE
		phase += TAU * (1400.0 - 800.0 * minf(t * 8.0, 1.0)) / RATE
		s[i] = sin(phase) * exp(-t * 20.0) * 0.5
	return _wav(s)


# Резкий диссонанс для испуга.
static func _make_sting() -> AudioStreamWAV:
	var s := _buf(2.6)
	for i in s.size():
		var t := float(i) / RATE
		var env := minf(t * 60.0, 1.0) * exp(-t * 1.3)
		var v := sin(TAU * 110.0 * t) + sin(TAU * 116.5 * t) + 0.8 * sin(TAU * 155.6 * t) + 0.6 * sin(TAU * 233.1 * t)
		v += 0.25 * (sin(TAU * 1830.0 * t) + sin(TAU * 1897.0 * t)) * exp(-t * 2.5)
		v += randf_range(-1.0, 1.0) * exp(-t * 12.0) * 0.8
		s[i] = v * env * 0.22
	return _wav(s)


static func _make_whisper() -> AudioStreamWAV:
	var dur := 1.8
	var s := _buf(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := randf_range(-1.0, 1.0)
		lp += 0.15 * (n - lp)
		var band := n - lp
		var env := (0.5 + 0.5 * sin(TAU * 3.3 * t + 2.0 * sin(TAU * 1.1 * t))) * sin(PI * t / dur)
		s[i] = band * env * 0.45
	return _wav(s)


static func _make_hum() -> AudioStreamWAV:
	var s := _buf(1.0)
	for i in s.size():
		var t := float(i) / RATE
		s[i] = 0.2 * sin(TAU * 50.0 * t) + 0.1 * sin(TAU * 100.0 * t) + 0.05 * sin(TAU * 150.0 * t)
	return _wav(s, true)


# Полсекунды: семь щелчков храповика и вой шестерёнок с моторчиком — бесшовная петля.
static func _make_crank() -> AudioStreamWAV:
	var dur := 0.5
	var s := _buf(dur)
	var clicks := 7
	for i in s.size():
		var t := float(i) / RATE
		var tc := fmod(t, dur / clicks)
		var click := randf_range(-1.0, 1.0) * exp(-tc * 260.0) * 0.55
		var whine := sin(TAU * 360.0 * t) * 0.08 + sin(TAU * 720.0 * t) * 0.04
		var motor := (fmod(t * 90.0, 1.0) * 2.0 - 1.0) * 0.07
		s[i] = click + whine + motor
	return _wav(s, true)


# Звонок советского телефона: молоточек бьёт по двум чашкам 25 раз в секунду, две трели — и тишина.
static func _make_phone(loop: bool) -> AudioStreamWAV:
	var s := _buf(3.0)
	for i in s.size():
		var t := float(i) / RATE
		var on := t < 0.4 or (t > 0.6 and t < 1.0)
		if not on:
			continue
		var strike := fmod(t, 0.04)
		var bell := sin(TAU * 1200.0 * t) * 0.5 + sin(TAU * 1640.0 * t) * 0.35 + sin(TAU * 2510.0 * t) * 0.15
		s[i] = bell * exp(-strike * 60.0) * 0.5
	return _wav(s, loop)


static func _make_clank() -> AudioStreamWAV:
	var s := _buf(0.6)
	for i in s.size():
		var t := float(i) / RATE
		var v := sin(TAU * 420.0 * t) + 0.7 * sin(TAU * 1130.0 * t) + 0.4 * sin(TAU * 2370.0 * t)
		s[i] = (v * exp(-t * 9.0) * 0.3 + randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.5)
	return _wav(s)


static func _make_click() -> AudioStreamWAV:
	var s := _buf(0.05)
	for i in s.size():
		var t := float(i) / RATE
		s[i] = randf_range(-1.0, 1.0) * exp(-t * 200.0) * 0.6
	return _wav(s)


static func _make_rumble() -> AudioStreamWAV:
	var dur := 3.5
	var s := _buf(dur)
	var lp := 0.0
	var lp2 := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += 0.02 * (randf_range(-1.0, 1.0) - lp)
		lp2 += 0.05 * (lp - lp2)
		var env := minf(t * 4.0, 1.0) * exp(-t * 1.1)
		var knock := 0.0
		if randf() < 0.0004:
			knock = randf_range(-1.0, 1.0)
		s[i] = clampf(lp2 * 9.0 * env + knock * env, -1.0, 1.0)
	return _wav(s)


static func _make_heartbeat() -> AudioStreamWAV:
	var s := _buf(0.6)
	for i in s.size():
		var t := float(i) / RATE
		var a := sin(TAU * 52.0 * t) * exp(-t * 22.0)
		var t2 := t - 0.26
		var b := 0.0
		if t2 > 0.0:
			b = 0.7 * sin(TAU * 48.0 * t2) * exp(-t2 * 22.0)
		s[i] = (a + b) * 0.9
	return _wav(s)


static func _make_flame() -> AudioStreamWAV:
	var s := _buf(1.0)
	var lp := 0.0
	var lp2 := 0.0
	for i in s.size():
		var n := randf_range(-1.0, 1.0)
		lp += 0.3 * (n - lp)
		lp2 += 0.02 * (n - lp2)
		s[i] = (lp - lp2) * 0.5
	return _wav(s, true)


static func _make_pickup() -> AudioStreamWAV:
	var s := _buf(0.25)
	for i in s.size():
		var t := float(i) / RATE
		var f := 600.0 if t < 0.1 else 900.0
		s[i] = sin(TAU * f * t) * exp(-fmod(t, 0.1) * 30.0) * 0.25
	return _wav(s)


# Скрип тяжёлой крышки люка.
static func _make_creak() -> AudioStreamWAV:
	var dur := 1.3
	var s := _buf(dur)
	var phase := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 95.0 + 40.0 * sin(t * 7.0) + 25.0 * sin(t * 23.0)
		phase += f / RATE
		var saw := fmod(phase, 1.0) * 2.0 - 1.0
		var env := minf(t * 8.0, 1.0) * minf((dur - t) * 4.0, 1.0)
		s[i] = (saw * 0.35 + randf_range(-1.0, 1.0) * 0.08) * env
	return _wav(s)


# Ступенька металлической лестницы.
static func _make_rung() -> AudioStreamWAV:
	var s := _buf(0.18)
	for i in s.size():
		var t := float(i) / RATE
		var v := 0.6 * sin(TAU * 880.0 * t) + 0.35 * sin(TAU * 2310.0 * t)
		s[i] = (v * exp(-t * 28.0) + randf_range(-1.0, 1.0) * exp(-t * 150.0)) * 0.4
	return _wav(s)


# Помехи рации: шипение с треском. Короткий вариант начинается писком.
static func _make_radio(dur: float, loop: bool) -> AudioStreamWAV:
	var s := _buf(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := randf_range(-1.0, 1.0)
		lp += 0.35 * (n - lp)
		var band := n - lp
		var crackle := randf_range(-1.0, 1.0) if randf() < 0.002 else 0.0
		var v := band * (0.25 + 0.15 * sin(TAU * 3.0 * t)) + crackle * 0.8
		if not loop:
			v *= minf((dur - t) * 6.0, 1.0)
			if t < 0.08:
				v = sin(TAU * 1200.0 * t) * 0.3
		s[i] = v
	return _wav(s, loop)


# Выстрел в тоннеле: резкий хлопок и долгий гул эха.
static func _make_gunshot() -> AudioStreamWAV:
	var s := _buf(1.4)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := randf_range(-1.0, 1.0)
		lp += 0.08 * (n - lp)
		var crack := n * exp(-t * 60.0)
		var boom := sin(TAU * 55.0 * t) * exp(-t * 9.0)
		var tail := lp * 3.0 * exp(-t * 2.2)
		s[i] = clampf(crack * 0.9 + boom * 0.7 + tail * 0.6, -1.0, 1.0)
	return _wav(s)


# Шипение существа.
static func _make_hiss() -> AudioStreamWAV:
	var dur := 1.1
	var s := _buf(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := randf_range(-1.0, 1.0)
		lp += 0.5 * (n - lp)
		var env := minf(t * 10.0, 1.0) * minf((dur - t) * 3.0, 1.0) * (0.7 + 0.3 * sin(TAU * 17.0 * t))
		s[i] = (n - lp) * env * 0.6
	return _wav(s)


# Дождь за окном: мягкий шум с редкими каплями по стеклу (петля 4 с).
static func _make_rain() -> AudioStreamWAV:
	var s := _buf(4.0)
	var lp := 0.0
	var lp2 := 0.0
	var drop := 0.0
	for i in s.size():
		var n := randf_range(-1.0, 1.0)
		lp += 0.25 * (n - lp)
		lp2 += 0.03 * (lp - lp2)
		if randf() < 0.0006:
			drop = randf_range(0.3, 0.7)
		drop *= 0.992
		s[i] = (lp - lp2) * 0.35 + drop * randf_range(-1.0, 1.0) * 0.4
	return _wav(s, true)


# Ход настенных часов (петля 2 с: тик и так).
static func _make_tick() -> AudioStreamWAV:
	var s := _buf(2.0)
	for i in s.size():
		var t := float(i) / RATE
		var a := fmod(t, 1.0)
		var f := 3200.0 if t < 1.0 else 2700.0
		s[i] = sin(TAU * f * a) * exp(-a * 160.0) * 0.35 + randf_range(-1.0, 1.0) * exp(-a * 400.0) * 0.2
	return _wav(s, true)


# Судорожный вдох после задержки дыхания.
static func _make_gasp() -> AudioStreamWAV:
	var dur := 0.9
	var s := _buf(dur)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var n := randf_range(-1.0, 1.0)
		lp += 0.3 * (n - lp)
		var env := minf(t * 12.0, 1.0) * exp(-t * 3.0)
		s[i] = (n - lp * 0.6) * env * 0.7 * (0.8 + 0.2 * sin(TAU * 9.0 * t))
	return _wav(s)


# Дизель-генератор: тарахтящий низкий цикл (петля 1 с).
static func _make_engine() -> AudioStreamWAV:
	var s := _buf(1.0)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var cyc := fmod(t * 25.0, 1.0)
		lp += 0.1 * (randf_range(-1.0, 1.0) - lp)
		var pulse := exp(-cyc * 9.0)
		s[i] = clampf((sin(TAU * 50.0 * t) * 0.3 + lp * 2.0) * (0.3 + pulse) * 0.6, -1.0, 1.0)
	return _wav(s, true)


# Петля нужна только кабелю под напряжением. Одиночный разряд должен завершиться сам.
static func _make_sparks(loop: bool) -> AudioStreamWAV:
	var s := _buf(1.0 if loop else 0.32)
	var burst := 0.0 if loop else 1.0
	for i in s.size():
		if randf() < 0.0015:
			burst = 1.0
		burst *= 0.995
		s[i] = randf_range(-1.0, 1.0) * burst * 0.6 + 0.05 * sin(TAU * 100.0 * float(i) / RATE)
		if not loop:
			var t := float(i) / RATE
			s[i] *= smoothstep(0.0, 0.004, t) * (1.0 - smoothstep(0.12, 0.32, t))
	return _wav(s, loop)


# Топот сотни лапок.
static func _make_scuttle() -> AudioStreamWAV:
	var dur := 1.6
	var s := _buf(dur)
	var tick := 0.0
	for i in s.size():
		var t := float(i) / RATE
		if randf() < 0.012:
			tick = randf_range(0.3, 1.0)
		tick *= 0.9
		s[i] = randf_range(-1.0, 1.0) * tick * 0.5 * sin(PI * t / dur)
	return _wav(s)


# Насос: хлюпающее чавканье (петля 2 с).
static func _make_pump() -> AudioStreamWAV:
	var s := _buf(2.0)
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		lp += 0.05 * (randf_range(-1.0, 1.0) - lp)
		var cyc := fmod(t, 1.0)
		var stroke := sin(PI * cyc) * (0.6 + 0.4 * sin(TAU * 3.0 * t))
		s[i] = clampf(lp * 4.0 * stroke + 0.15 * sin(TAU * 70.0 * t) * stroke, -1.0, 1.0)
	return _wav(s, true)


# Скример: визг из нескольких расстроенных «пил», тон рывками ползёт вверх и дрожит,
# поверх — хрип (шум) и удар в начале. Перегруз мягким ограничителем — чтобы било по ушам.
static func _make_scream() -> AudioStreamWAV:
	var dur := 2.8
	var s := _buf(dur)
	var phases := [0.0, 0.0, 0.0, 0.0]
	var detune := [1.0, 1.013, 0.987, 2.01]
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var base := 520.0 + 380.0 * minf(t / 0.35, 1.0) + 90.0 * sin(TAU * 6.5 * t) + 60.0 * sin(TAU * 13.0 * t + 1.3)
		var v := 0.0
		for k in phases.size():
			phases[k] = fmod(phases[k] + base * detune[k] / RATE, 1.0)
			v += (2.0 * phases[k] - 1.0) * (0.5 if k == 3 else 1.0)
		var n := randf_range(-1.0, 1.0)
		lp += 0.35 * (n - lp)
		v += lp * 2.2
		v += sin(TAU * 55.0 * t) * 3.0 * exp(-t * 6.0)  # удар
		var env := minf(t * 80.0, 1.0) * minf((dur - t) * 2.5, 1.0)
		s[i] = tanh(v * 0.9) * env * 0.95
	return _wav(s)


# Сквозняк в тоннеле: шум через два фильтра, медленные порывы. Петля 8 с; конец плавно
# перетекает в начало, чтобы не было щелчка на стыке.
static func _make_wind() -> AudioStreamWAV:
	var loop := 8.0
	var fade := 1.0
	var raw := _buf(loop + fade)
	var lp := 0.0
	var lp2 := 0.0
	var hp := 0.0
	for i in raw.size():
		var t := float(i) / RATE
		var n := randf_range(-1.0, 1.0)
		lp += 0.06 * (n - lp)
		lp2 += 0.06 * (lp - lp2)
		hp += 0.004 * (lp2 - hp)
		var gust := 0.55 + 0.3 * sin(TAU * t / 8.0) + 0.15 * sin(TAU * t / 2.0 + 1.0)
		raw[i] = (lp2 - hp) * 6.0 * gust
	var s := _buf(loop)
	var nf := int(fade * RATE)
	for i in s.size():
		var v := raw[i]
		if i < nf:
			var k := float(i) / nf
			v = raw[i] * k + raw[i + s.size()] * (1.0 - k)
		s[i] = clampf(v, -1.0, 1.0) * 0.5
	return _wav(s, true)


# Тёмный пэд: частоты подобраны так, чтобы за 12 с укладывалось целое число периодов, —
# петля без стыка. Пары тонов чуть расстроены (beat — разница в Гц) и медленно «дышат».
static func _make_pad(freqs: Array, beat: float) -> AudioStreamWAV:
	var loop := 12.0
	var s := _buf(loop)
	var amps := []
	for k in freqs.size():
		amps.append(1.0 / (1.0 + k * 0.6))
	amps[freqs.size() - 1] *= 0.25 if freqs[freqs.size() - 1] > 500.0 else 1.0
	for i in s.size():
		var t := float(i) / RATE
		var v := 0.0
		for k in freqs.size():
			var f: float = freqs[k]
			var a: float = amps[k] * (0.6 + 0.4 * sin(TAU * t * (k + 1) / loop + k))
			v += a * (sin(TAU * f * t) + 0.8 * sin(TAU * (f + beat) * t) + 0.15 * sin(TAU * 2.0 * f * t))
		s[i] = v * 0.09
	return _wav(s, true)


# Стон металла где-то далеко: низкий тон медленно сползает вниз, неровные обертоны и скрежет.
static func _make_groan() -> AudioStreamWAV:
	var dur := 3.6
	var s := _buf(dur)
	var ph := 0.0
	var lp := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var f := 62.0 - 14.0 * (t / dur) + 3.0 * sin(TAU * 4.5 * t) * (t / dur)
		ph += f / RATE
		var v := sin(TAU * ph) + 0.5 * sin(TAU * ph * 2.03) + 0.3 * sin(TAU * ph * 3.1) + 0.2 * sin(TAU * ph * 5.37)
		lp += 0.1 * (randf_range(-1.0, 1.0) - lp)
		v += lp * 1.5 * (0.5 + 0.5 * sin(TAU * 9.0 * t))
		var env := minf(t * 1.5, 1.0) * minf((dur - t) * 1.2, 1.0)
		s[i] = tanh(v * 0.6) * env * 0.5
	return _wav(s)


## Один и тот же короткий удар можно узнать и в стене, и в трубке.
## Разные резонансы у тяжёлой двери и у лёгкого ответа со стороны квартиры.
static func door_tap(reply := false) -> AudioStream:
	var key := "answer" if reply else "door_tap"
	if not _cache.has(key):
		var s := _buf(0.42)
		var rng := RandomNumberGenerator.new()
		rng.seed = 48
		var pitch := 1.48 if reply else 1.0
		for i in s.size():
			var t := float(i) / RATE
			var a := TAU * pitch * t
			var wood := 0.53 * sin(119.0 * a) * exp(-16.0 * t) + 0.26 * sin(247.0 * a) * exp(-28.0 * t)
			var strike := (0.28 * sin(711.0 * a) + rng.randf_range(-0.25, 0.25)) * exp(-110.0 * t)
			s[i] = (wood + strike) * minf(1.0, 1300.0 * t)
		_cache[key] = _wav(s)
	return _cache[key]
