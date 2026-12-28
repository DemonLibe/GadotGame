extends SceneTree
## Только на пустом профиле. Директория на месте .tmp имитирует отказ записи.
var failed := false
var events: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)


func _put(path: String, data: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	_check(file != null, path)
	if file:
		file.store_string(data)
		file.close()


func _run() -> void:
	var game = root.get_node("Game")
	var settings = root.get_node("Settings")
	var wallet = root.get_node("Meta")
	var awards = root.get_node("Achievements")
	var store = root.get_node("SaveStore")
	var paths := [game.SAVE_PATH, game.EPISODE_FILE, game.CHANNEL_PATH, wallet.SAVE_PATH, awards.SAVE_PATH, settings.PATH]
	for path in paths:
		for suffix in ["",".tmp",".bak",".bak.tmp"]:
			if FileAccess.file_exists(path + suffix) or DirAccess.dir_exists_absolute(path + suffix):
				push_error("Для проверки сохранений нужен пустой профиль")
				quit(1)
				return
	store.status.connect(func(path, event): events.append([path,event]))
	_check(game.load_day() == 1 and not game.active_run and events.is_empty(), "Empty profile")

	_put(game.SAVE_PATH,"[progress]\nday=3\n")
	_check(game.load_day() == 3 and game.active_run, "Legacy shift")
	game.lift_floor = 3
	game.knock = Vector2(.27,.71)
	game.save_day(7)
	game.write_episode({"place":6,"battery":76.5,"cells":2,"signed":true})
	game.trace_channel()
	wallet.earn(1000,"test")
	_check(wallet.buy_upgrade("lamp") and wallet.money == 700, "Upgrade")
	_check(wallet.save_for_operation(100) == 100, "Transfer")
	awards.unlock("hid")
	settings.set_value("subtitle_scale",1.4)
	settings.set_value("language","en")
	for path in paths:
		_check(FileAccess.file_exists(path) and FileAccess.file_exists(path+".bak"),path)
		var data := FileAccess.get_file_as_string(path)
		_check(data == FileAccess.get_file_as_string(path+".bak"),"Mirror " + path)
		_put(path, data.left(data.length()-5))

	_check(game.load_day() == 7 and game.lift_floor == 3 and game.knock.is_equal_approx(Vector2(.27,.71)),"Checkpoint")
	_check(game.read_episode().get("place")==6 and game.read_episode().get("signed"),"Episode")
	_check(store.read_config(game.CHANNEL_PATH,game._valid_tape).get_value("archive","found"),"Channel")
	var account: ConfigFile = store.read_config(wallet.SAVE_PATH,wallet._valid_wallet)
	_check(account.get_value("meta","money")==600 and account.get_value("meta","savings")==100
		and account.get_value("meta","levels").get("lamp")==1,"Wallet")
	_check(store.read_config(awards.SAVE_PATH,awards._valid_awards).get_value("a","got").has("hid"),"Awards")
	settings._values["subtitle_scale"] = 1.0
	settings._load()
	_check(is_equal_approx(settings.get_value("subtitle_scale"),1.4),"Settings")
	for path in paths:
		_check(events.has([path,"restored"]), "No recovery event " + path)
		_check(FileAccess.get_file_as_string(path) == FileAccess.get_file_as_string(path+".bak"), "Repair " + path)

	_put(game.SAVE_PATH,"[progress]\nday=99\n")
	_check(game.load_day()==7, "Out-of-range day")
	_check(DirAccess.remove_absolute(game.SAVE_PATH)==OK and game.load_day()==7, "Missing primary")
	game.write_episode({})
	_check(game.read_episode().is_empty(),"Intentional reset")
	_put(game.EPISODE_FILE,"[archive]\nentry=42\n")
	_check(game.read_episode().is_empty(),"Completed episode resurrected")
	_put(game.EPISODE_FILE,"")
	_put(game.EPISODE_FILE+".bak","")
	_check(game.read_episode().is_empty() and events.has([game.EPISODE_FILE,"damaged"]), "Both corrupt")
	game.write_episode({"place":0,"battery":90.0,"cells":1})
	_check(game.read_episode().is_empty(),"Depot incorrectly resumable")

	# При ошибке движения денег не должно быть ни в игре, ни на диске.
	var prev := FileAccess.get_file_as_string(wallet.SAVE_PATH)
	for path in paths:
		_check(DirAccess.make_dir_absolute(path+".tmp")==OK,"Setup " + path)
	paused = true
	_check(not wallet.buy_upgrade("lamp") and wallet.level("lamp")==1, "Free upgrade")
	_check(not wallet.spend(120) and wallet.save_for_operation(100)==0,"False sale")
	_check(wallet.money==600 and wallet.savings==100 and wallet.sent_this_shift==100, "Wallet rollback")
	_check(prev==FileAccess.get_file_as_string(wallet.SAVE_PATH),"Balance on disk")
	game.save_day(5)
	game.write_episode({"place":7,"battery":81.0,"cells":1})
	game.trace_channel(true)
	awards.unlock("brave")
	settings.set_value("subtitle_solid",true)
	for path in paths:
		_check(events.has([path,"failed"]), "No write warning " + path)
		_check(DirAccess.remove_absolute(path+".tmp")==OK,"Unblock " + path)
	_check(game.load_day()==7, "Failed write replaced checkpoint")
	for i in 4:
		await process_frame
	_check(store._label.visible and store._label.is_visible_in_tree(),"Hidden by pause")
	for i in 16:
		if store._active == ["meta.cfg","failed"]:
			break
		store._remaining = 0
		await process_frame
	_check("Save failed" in store._label.text, "No English wallet warning")
	_check(root.get_visible_rect().encloses(store._label.get_global_rect()),"Warning does not fit")
	paused = false
	_check(DirAccess.make_dir_absolute(wallet.SAVE_PATH+".bak.tmp")==OK, "Backup staging")
	_check(wallet.spend(50) and events.has([wallet.SAVE_PATH,"backup"]), "Saved but backup failed")
	_check(DirAccess.remove_absolute(wallet.SAVE_PATH+".bak.tmp")==OK,"Backup unblocked")
	_check(store.read_config(wallet.SAVE_PATH,wallet._valid_wallet).get_value("meta","money")==550,"Stale backup preferred")
	print("SAVES FAILED" if failed else "SAVES OK")
	quit(int(failed))
