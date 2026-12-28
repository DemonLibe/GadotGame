extends SceneTree
## Считаем выплаты на пути через обвал до начала седьмой смены.
## Использовать только в отдельном профиле, как и check_saves.gd.
var game
var wallet
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	game = root.get_node("Game")
	wallet = root.get_node("Meta")
	for path in [wallet.SAVE_PATH, game.SAVE_PATH]:
		for suffix in ["", ".bak", ".tmp", ".bak.tmp"]:
			if FileAccess.file_exists(path + suffix) or DirAccess.dir_exists_absolute(path + suffix):
				push_error("Для расчёта нужен пустой профиль")
				quit(1)
				return
	root.get_node("SaveStore").status.connect(func(path, event):
		push_error("Unexpected save event %s %s" % [path, event])
		failed = true)
	var pairs := []
	for second in game.POOL:
		if game.POOL[second] > 2:
			continue
		for third in game.POOL:
			# В третью смену вагонетка уже занята сюжетным поручением.
			if game.POOL[third] <= 3 and third != "cartpush":
				pairs.append([second, third])
	if pairs.is_empty():
		push_error("No shift combinations")
		quit(1)
		return
	_compare(pairs, "required", false, false)
	_compare(pairs, "required+battery", false, true)
	_compare(pairs, "required+battery+note", false, true, true)
	_compare(pairs, "optional", true, false)
	_compare(pairs, "optional+battery", true, true)
	if not failed:
		print("ECONOMY OK")
	quit(1 if failed else 0)


func _compare(pairs: Array, label: String, optional: bool, battery: bool, note := false) -> void:
	var paid := 0
	var available: Array[int] = []
	for pair in pairs:
		wallet.money = 0
		wallet.new_run()
		game.reset_story()
		for day in range(1, game.LAST_DAY + 1):
			game.day = day
			wallet.new_shift(day)
			if day == 2 and battery and not wallet.spend(wallet.SUPPLIES["battery"][2]):
				push_error("Battery purchase failed")
				failed = true
			# Оклад доступен у шкафа только при следующем подъёме в дежурку.
			wallet.save_for_operation(wallet.money)
			if day == game.LAST_DAY:
				break
			if day in [2, 3]:
				game._task_day = day
				game.extra_task = pair[day - 2]
			game.build_tasks(day)
			if day in [2, 3] and game.extra_task != pair[day - 2]:
				push_error("Invalid task pair %s" % [pair])
				failed = true
			for task in game.tasks:
				if optional or not task.get("optional", false):
					game.report(task.kind, task.target)
			if day == game.FINAL_DAY:
				# Эту цель добавляет director.gd после осмотра решётки.
				game.add_task("inspect:nest", "48", 1)
				game.report("inspect:nest")
			if day == 3 and note:
				wallet.earn(wallet.PAY_NOTE, "note")
			wallet.pay_once("shift", wallet.shift_pay(day), "shift")
		available.append(wallet.savings + wallet.money)
		if wallet.operation_paid():
			paid += 1
		# При покупке без дополнительной работы допускаем небольшой дефицит.
		elif optional or note or not battery or wallet.OPERATION_COST - wallet.savings > wallet.PAY_NOTE:
			push_error("%s %s saved %d" % [label, pair, wallet.savings])
			failed = true
	print("%s %d/%d total %d..%d" % [label, paid, pairs.size(), available.min(), available.max()])
