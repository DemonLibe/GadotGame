class_name KeyLayout
extends RefCounted
## Первичные физические клавиши. Стрелки, Ctrl, цифры и обе кнопки мыши остаются доступны.
const DEFAULTS := {
	"move_forward":KEY_W, "move_back":KEY_S, "move_left":KEY_A, "move_right":KEY_D,
	"run":KEY_SHIFT, "crouch":KEY_C, "jump":KEY_SPACE, "lean_left":KEY_Z, "lean_right":KEY_X,
	"interact":KEY_E, "inspect":KEY_Q, "flashlight":KEY_F, "crank":KEY_R, "throw":KEY_G,
	"listen":KEY_V, "tune":KEY_T, "tasks":KEY_TAB, "diary":KEY_J
}
const SECONDARY := {
	"move_forward":KEY_UP, "move_back":KEY_DOWN, "move_left":KEY_LEFT, "move_right":KEY_RIGHT,
	"crouch":KEY_CTRL
}
static var current: Dictionary = {}
static var _tokens := {}
static var _pattern := RegEx.new()


static func allowed(code: int) -> bool:
	return (code >= KEY_A and code <= KEY_Z) or code in [KEY_SHIFT,KEY_SPACE,KEY_TAB]


static func valid(keys: Dictionary) -> bool:
	var seen := {}
	for action in DEFAULTS:
		var code = keys.get(action, DEFAULTS[action])
		if not code is int or not allowed(code) or seen.has(code):
			return false
		seen[code] = true
	return true


static func apply(overrides: Dictionary) -> void:
	var layout := DEFAULTS.duplicate()
	if valid(overrides):
		for action in DEFAULTS:
			layout[action] = overrides.get(action,DEFAULTS[action])
	if current == layout:
		return
	current = layout
	for action in DEFAULTS:
		_bind(action,current[action])
	# Клавиша динамо на экране финала начинает новую игру.
	_bind("restart",current.crank)
	if not _pattern.is_valid():
		# Меняем отдельные обозначения в подсказках, не буквы внутри слов, V-1 и т. п.
		_pattern.compile(r"(*UCP)\b(WASD|Shift|Tab|Space|Пробел|A(?= / D)|[WSDCEQFRGVTJZX])\b(?!-\d)")
		for action in DEFAULTS:
			_tokens[OS.get_keycode_string(DEFAULTS[action])] = action
		_tokens["Пробел"] = "jump"


static func _bind(action: String, code: int) -> void:
	if InputMap.has_action(action):
		if Input.is_action_pressed(action):
			Input.action_release(action)
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action)
	var keys := [code]
	if SECONDARY.has(action):
		keys.append(SECONDARY[action])
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action,ev)
	if action == "listen":
		var right := InputEventMouseButton.new()
		right.button_index = MOUSE_BUTTON_RIGHT
		InputMap.action_add_event(action,right)


static func cap(action: String) -> String:
	var code: int = current.get(action,DEFAULTS[action])
	return TranslationServer.translate("Пробел") if code == KEY_SPACE else OS.get_keycode_string(code)


static func hint(text: String) -> String:
	if text.is_empty() or current == DEFAULTS or not _pattern.is_valid():
		return text
	# Обратный порядок исключает каскадные замены, в том числе при обмене клавиш.
	var matches := _pattern.search_all(text)
	matches.reverse()
	for found in matches:
		var token := found.get_string()
		var value := token
		if token == "WASD":
			value = movement()
		elif _tokens.has(token):
			value = cap(_tokens[token])
		text = text.left(found.get_start()) + value + text.substr(found.get_end())
	return text


static func movement() -> String:
	return "%s %s %s %s" % [cap("move_forward"),cap("move_left"),cap("move_back"),cap("move_right")]
