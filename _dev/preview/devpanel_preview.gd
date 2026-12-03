extends SceneTree

# Roteiro de previa do painel de dev (nao e teste). Grave com:
# godot --path . --resolution 1920x1080 --write-movie out.avi --fixed-fps 30 -s _dev/preview/devpanel_preview.gd
# Dirige a UI como um usuario: emite pressed nos botoes reais, text_changed na busca etc.

const FPS := 30


func _initialize() -> void:
	_run()


func _wait(sec: float) -> void:
	for i in int(sec * FPS):
		await process_frame


func _find_button(root_node: Node, text: String) -> Button:
	if root_node is Button and (root_node as Button).text == text:
		return root_node
	for c in root_node.get_children():
		var r: Button = _find_button(c, text)
		if r != null:
			return r
	return null


func _f1() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_F1
	ev.pressed = true
	Input.parse_input_event(ev)


func _run() -> void:
	await process_frame
	await process_frame
	var gs: Node = root.get_node("/root/GameState")
	var ps = load("res://scripts/ui/dev_panel.gd")
	ps.ignore_rules = false
	ps.pet_order.clear()
	ps.fire_trail_variant = ""
	ps.active_tab = 0
	gs.dev_mode = true
	change_scene_to_file("res://scenes/main.tscn")
	var panel: Node = null
	for i in 240:
		await process_frame
		if current_scene != null:
			panel = current_scene.get_node_or_null("DevPanel")
			if panel != null:
				break
	if panel == null:
		print("PREVIEW: sem DevPanel")
		quit(1)
		return
	# Vida infinita (como o toggle da aba Mundo) pra nao morrer durante o video.
	load("res://scripts/ui/dev/dev_actions.gd").set_godmode(true)
	# Nunca recarrega a run de verdade no video.
	panel.reload_fn = func(_snap: Dictionary) -> void: pass
	await _wait(2.0)

	var bt = panel.build_tab
	# 1) Busca "fogo"
	bt.search.text = "fogo"
	bt.search.text_changed.emit("fogo")
	await _wait(1.5)
	# 2) Fogo nivel 2
	(bt.row("fire_arrow").get_node("Pip2") as Button).pressed.emit()
	await _wait(1.5)
	# 3) rastro "flecha"
	var tg: Button = bt.row("fire_arrow").get_node("TrailToggle")
	tg.pressed.emit()
	await _wait(1.5)
	# 4) limpa busca
	bt.search.text = ""
	bt.search.text_changed.emit("")
	await _wait(1.0)
	# 5) Elementais: Profano travado (fogo exclusivo)
	bt.set_filter("elemental")
	await _wait(2.5)
	# 6) Salva -> Multi Arrow nivel 3
	bt.set_filter("volley")
	await _wait(1.0)
	(bt.row("multi_arrow").get_node("Pip3") as Button).pressed.emit()
	await _wait(2.0)
	bt.set_filter("")
	await _wait(1.0)
	# 7) Inimigos
	panel.tabs.current_tab = 1
	await _wait(1.0)
	var q5: Button = _find_button(panel.pages[1], "5")
	if q5 != null:
		q5.button_pressed = true
		q5.pressed.emit()
	await _wait(1.0)
	var mk: Button = _find_button(panel.pages[1], panel.tr("DEV_ENEMY_MONKEY"))
	if mk != null:
		mk.pressed.emit()
	await _wait(3.0)
	# 8) Waves, Mundo, Avancado
	panel.tabs.current_tab = 2
	await _wait(2.0)
	panel.tabs.current_tab = 3
	await _wait(2.0)
	panel.tabs.current_tab = 4
	await _wait(2.0)
	panel.tabs.current_tab = 0
	await _wait(1.0)
	# 9) F1 esconde / mostra
	_f1()
	await _wait(2.0)
	_f1()
	await _wait(2.0)

	ps.ignore_rules = false
	ps.pet_order.clear()
	ps.fire_trail_variant = ""
	ps.active_tab = 0
	gs.dev_mode = false
	gs.dev_godmode = false
	quit(0)
