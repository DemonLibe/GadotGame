extends SceneTree
## Проверить все файлы озвучки. Подмена английского файла русским считается ошибкой.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game = root.get_node("Game")
	var settings = root.get_node("Settings")
	settings.persist = false
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://voice/lines.json"))
	if not manifest is Dictionary or not manifest.get("lines") is Dictionary or manifest.lines.is_empty():
		push_error("Missing voice manifest")
		quit(1)
		return
	var failed := false
	for language in ["ru", "en"]:
		settings.set_value("language", language)
		var folder := "res://voice/en/" if language == "en" else "res://voice/"
		for id in manifest.lines:
			var path: String = game.voice_path(id)
			var clip := load(path) as AudioStream
			var key := path.trim_prefix("res://voice/")
			var gain: float = game.voice_gain(path)
			if not game._voice_levels.has(key) or not is_finite(gain) or gain > 4.0:
				push_error("Missing or invalid voice level " + key)
				failed = true
			if path != folder + id + ".ogg" or not clip or clip.get_length() < 0.15:
				push_error("Missing voice clip %s/%s" % [language, id])
				failed = true
		print(language, " ", manifest.lines.size())
	print("VOICES FAILED" if failed else "VOICES OK")
	quit(1 if failed else 0)
