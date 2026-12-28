extends SceneTree
## Все ветки меню с полной раскладкой кнопок и отдельным профилем.
var failed := false
var resumed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _settle() -> void:
	for i in 5:
		await process_frame


func _cancel() -> void:
	for pressed in [true,false]:
		var ev := InputEventAction.new()
		ev.action = "ui_cancel"
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await process_frame
	await _settle()


func _fits(node: Control, tag: String) -> void:
	var rect := node.get_global_rect()
	_check(node.is_visible_in_tree() and root.get_visible_rect().grow(1).encloses(rect),"%s %s / %s" % [tag,rect,root.get_visible_rect()])


func _physical(key: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		ev.keycode = key
		ev.pressed = down
		Input.parse_input_event(ev)
		await process_frame
	await _settle()


func _keys(menu, settings) -> void:
	var layout = load("res://scripts/key_layout.gd")
	menu._edit_keys.pressed.emit()
	await _settle()
	var editor = menu._key_panel
	_fits(menu._page,"Key editor")
	_fits(editor._buttons.diary,"Last key")
	_check(editor._buttons.size()==18,"Missing remappable keys")
	editor._buttons.interact.pressed.emit()
	await _physical(KEY_F)
	_check(editor._listening=="interact" and layout.cap("interact")=="E","Accepted duplicate key")
	await _physical(KEY_ESCAPE)
	_check(editor.is_visible_in_tree() and editor._listening.is_empty(),"Esc left key editor")
	editor._buttons.interact.pressed.emit()
	await _physical(KEY_H)
	_check(InputMap.action_get_events("interact")[0].physical_keycode==KEY_H,"Physical key not applied")
	_check(layout.hint("E — [E]")== "H — [H]","Stale key hints")
	editor._buttons.crank.pressed.emit()
	await _physical(KEY_E)
	_check(layout.hint("E / R")=="H / E" and layout.cap("crank")=="E","Cascading replacements")
	_check(InputMap.action_get_events("restart")[0].physical_keycode==KEY_E,"Restart mismatch")
	_check(InputMap.action_get_events("listen").size()==2,"Lost right click")
	await _physical(KEY_ESCAPE)
	_check(menu._guide.is_visible_in_tree() and root.gui_get_focus_owner()==menu._edit_keys,"Return to guide")
	_fits(menu._page,"Updated guide")
	menu._edit_keys.pressed.emit()
	editor._reset()
	_check(layout.cap("interact")=="E" and settings.get_value("keys").is_empty(),"Reset bindings")
	await _cancel()


func _run() -> void:
	var game = root.get_node("Game")
	var settings = root.get_node("Settings")
	if FileAccess.file_exists(game.SAVE_PATH) or FileAccess.file_exists(game.EPISODE_FILE) or FileAccess.file_exists(root.get_node("Meta").SAVE_PATH):
		push_error("Для проверки нужен отдельный профиль")
		quit(1)
		return
	settings.persist = false
	root.size = Vector2i(1280,720)
	game.tape_found = true
	game.active_run = true
	game.write_episode({"place":5,"battery":85.0,"cells":2})
	var menu = load("res://scripts/menu.gd").new()
	root.add_child(menu)
	menu.resume.connect(func(): resumed += 1)
	for lang in ["ru","en"]:
		settings.set_value("language",lang)
		for scale_factor in [1.25,1.0,.8]:
			settings.set_value("ui_scale",scale_factor)
			menu.show_main(7)
			await _settle()
			print(lang," ",scale_factor," ",root.get_visible_rect())
			_fits(menu._box,"Menu")
			_fits(menu._footer,"Hints")
			_check(not menu._box.get_global_rect().intersects(menu._footer.get_global_rect()),"Menu and keyboard strip overlap")
			_check(menu._buttons.get_child_count()==8,"Missing episode or save")
			var keys = menu._buttons.get_child(5)
			keys.grab_focus()
			keys.pressed.emit()
			await _settle()
			_fits(menu._page,"Key guide")
			await _keys(menu,settings)
			await _cancel()
			_check(root.gui_get_focus_owner()==keys,"Focus lost after key guide")
			menu.open_settings()
			var options = menu._settings
			for i in 4:
				options._tabs[i].pressed.emit()
				await _settle()
				_fits(menu._page,"Settings %d" % i)
				_fits(options._back,"Back %d" % i)
				_fits(options._pages[i],"Page %d" % i)
			options._rows["subtitle_scale"].value = 1.4
			_check(options._preview.get_theme_font_size("font_size")==28,"Subtitle preview")
			await _cancel()
			_check(not menu.is_settings_open(),"Settings stayed open")
			menu.open_achievements()
			await _settle()
			_fits(menu._page,"Achievements")
			_fits(menu._ach._back,"Exit achievements")
			await _cancel()
			menu._start_over()
			await _settle()
			_fits(menu._box,"Confirmation")
			_check(root.gui_get_focus_owner()==menu._buttons.get_child(0),"Unsafe default")
			await _cancel()
			_check(menu._mode=="main" and game.read_episode().get("place")==5,"Cancel lost episode")
			menu.show_pause(8)
			menu._toggle_controls()
			await _cancel()
			_check(resumed==0 and menu._box.visible,"Guide accidentally unpaused the game")
			menu.open_settings()
			_check(not options._language_row.visible,"In-game language selection")
			await _cancel()
			await _cancel()
			_check(resumed==1,"Pause exit")
			resumed=0
			menu.hide_all()
	menu.queue_free()
	await _settle()
	await _play_ui(settings,game)
	print("INTERFACE FAILED" if failed else "INTERFACE OK")
	await load("res://scripts/main.gd")._quit_after_audio(self,int(failed))


func _play_ui(settings, game) -> void:
	settings.set_value("ui_scale",1.25)
	settings.set_value("subtitle_solid",true)
	game.reset_story()
	game.pending_day = 1
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	m._smoke = true
	await create_timer(6.6).timeout
	var hud = m.hud
	var p = m.player
	hud.clear_messages()
	settings.set_value("shake",0.0)
	p.extra_shake = .12
	await _settle()
	_check(p.camera.position.is_zero_approx(),"Shake disabled")
	settings.set_value("shake",1.0)
	await _settle()
	_check(not p.camera.position.is_zero_approx(),"Shake enabled")
	p.extra_shake = 0.0
	settings.set_value("keys",{"interact":KEY_H,"diary":KEY_K,"tasks":KEY_M})
	hud.set_prompt("E — panel")
	_check(hud._prompt_key_label.text=="H" and hud._prompt.text=="panel","Prompt key")
	_check("K" in hud._book_foot.text and "H" in hud._note_hint.text,"Document hints")
	game.diary.clear()
	for i in 40:
		game.write_diary("Test entry " + str(i))
	await _physical(KEY_K)
	await _settle()
	_check(hud.is_diary_open(),"Remapped diary")
	_fits(hud._book,"Diary")
	_check(not hud._book.get_global_rect().intersects(hud._slots[2].get_global_rect()),"Diary covers inventory")
	p.hold("map")
	await _settle()
	_fits(hud._map,"Map")
	_check(not hud._map.get_global_rect().intersects(hud._slots[5].get_global_rect()),"Map covers inventory")
	_check(not hud._map.get_global_rect().intersects(hud._book.get_global_rect()),"Map covers diary")
	var bar = hud._book_text.get_v_scroll_bar()
	var last: float = bar.value
	var item: int = p.selected
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await _settle()
	_check(bar.value < last and p.selected==item,"Wheel should only scroll diary")
	await _physical(KEY_PAGEDOWN)
	_check(bar.value > last-1.0,"Page down")
	await _physical(KEY_ESCAPE)
	_check(not hud.is_diary_open() and not paused,"Diary Escape")
	settings.set_value("keys",{})
	hud.show_sheet()
	var brief: String = hud._tasks.text
	Input.action_press("tasks")
	await _settle()
	_fits(hud._slip,"Expanded tasks")
	_check(hud._tasks.text.length()>brief.length(),"Task list failed to expand")
	Input.action_release("tasks")
	hud._on_message("The light has gone out again. Wait until the last train has passed and come back up to the station.",Color.WHITE,5)
	await _settle()
	_check(hud._tasks.text==brief and hud._slip.size.y<145,"Summary stuck open")
	_fits(hud._subtitle,"Large captions")
	_check(hud._subtitle.get_line_count()>1 and hud._subtitle.get_theme_font_size("font_size")==28,"Caption size or wrap")
	_check(not hud._subtitle.get_global_rect().intersects(hud._slots[3].get_global_rect()),"Caption overlaps inventory")
	var meta = root.get_node("Meta")
	meta.money = 1000
	p.batteries = p.max_batteries()-1
	hud.open_shop(p)
	await _settle()
	var shop = hud._shop
	_fits(shop,"Supplies")
	_fits(shop._close,"Close supplies")
	var cell = shop._list.get_child(1).get_child(-1)
	_check(not cell.disabled,"Battery unavailable")
	cell.pressed.emit()
	await _settle()
	_check(shop._list.get_child(1).get_child(-1).disabled and meta.money==940 and p.batteries==p.max_batteries(),"Stale battery count")
	_check(root.gui_get_focus_owner()==shop._close,"Purchase lost focus")
	hud.close_shop()
	await create_timer(.4).timeout
	m.queue_free()
	await _settle()
