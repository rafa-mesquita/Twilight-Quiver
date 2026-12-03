extends SceneTree

# Smoke test: carrega a cena principal de verdade em dev mode e dirige o painel.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		failures += 1
		print("FAIL watchdog: timeout")
		_restore()
		print("FAILURES: ", failures)
		quit(1))
	_run()


func _restore() -> void:
	var ps = load("res://scripts/ui/dev_panel.gd")
	ps.ignore_rules = false
	ps.pet_order.clear()
	ps.fire_trail_variant = ""
	ps.active_tab = 0
	var g: Node = root.get_node_or_null("/root/GameState")
	if g != null:
		g.dev_mode = false


func _run() -> void:
	await process_frame
	await process_frame
	var gs: Node = root.get_node("/root/GameState")
	var panel_script = load("res://scripts/ui/dev_panel.gd")
	var actions = load("res://scripts/ui/dev/dev_actions.gd")
	var catalog = load("res://scripts/ui/dev/dev_catalog.gd")
	panel_script.ignore_rules = false
	panel_script.pet_order.clear()
	panel_script.fire_trail_variant = ""
	panel_script.active_tab = 0
	gs.dev_mode = true
	var err: int = change_scene_to_file("res://scenes/main.tscn")
	check(err == OK, "change_scene_to_file OK (%d)" % err)

	var panel: Node = null
	for i in 120:
		await process_frame
		if current_scene != null:
			panel = current_scene.get_node_or_null("DevPanel")
			if panel != null:
				break
	check(panel != null, "DevPanel apareceu")
	if panel == null:
		gs.dev_mode = false
		print("FAILURES: ", failures)
		quit(1)
		return
	await process_frame
	await process_frame

	# Captura qualquer reload ANTES de chamar request_level.
	var caps: Array = []
	panel.reload_fn = func(snap: Dictionary) -> void: caps.append(snap)

	var player: Node = actions.player(self)
	var wm: Node = actions.wave_manager(self)
	check(player != null and wm != null, "player e wave_manager existem")

	panel.request_level("fire_arrow", 2)
	check(player.get_upgrade_count("fire_arrow") == 2, "fire_arrow == 2")
	panel.request_level("multi_arrow", 3)
	check(player.get_upgrade_count("multi_arrow") == 3, "multi_arrow == 3")

	var lr: Dictionary = catalog.lock_reason("curse_arrow", actions.levels(self), panel.pet_cap())
	check(not lr.is_empty(), "curse_arrow travada por fire_arrow")

	caps.clear()
	panel.request_level("fire_arrow", 1)
	check(caps.size() == 1 and caps[0] == {"fire_arrow": 1, "multi_arrow": 3}, "reload recebe {fire_arrow:1, multi_arrow:3} (%s)" % str(caps))

	panel.request_level("arrow_tower", 1)
	check(int(wm.structure_levels().get("arrow_tower", 0)) == 1, "arrow_tower == 1")

	var before: int = get_nodes_in_group("enemy").size()
	actions.spawn_enemies(self, "monkey", 5)
	for i in 30:
		await process_frame
	var n: int = get_nodes_in_group("enemy").size()
	check(n - before >= 5, "grupo enemy cresceu >= 5 (%d -> %d)" % [before, n])

	panel_script.ignore_rules = false
	panel_script.pet_order.clear()
	panel_script.fire_trail_variant = ""
	panel_script.active_tab = 0
	gs.dev_mode = false
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
