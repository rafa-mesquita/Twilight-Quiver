extends SceneTree

# Correcoes da revisao final: I1 foco da busca, I2 cadeado/tooltips, I3 painel some
# com a loja, I4 refresh por upgrade_applied, M1 chips, M3 roleta c/ tide_arrow.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


class PlayerStub extends Node:
	signal upgrade_applied(id: String, level: int)
	var counts: Dictionary = {}
	var fire_trail_variant: String = "player_first"
	var gold: int = 0

	func get_upgrade_count(id: String) -> int:
		return int(counts.get(id, 0))

	func apply_upgrade(id: String) -> void:
		counts[id] = int(counts.get(id, 0)) + 1
		upgrade_applied.emit(id, counts[id])


func _initialize() -> void:
	await process_frame
	await process_frame

	var stub := PlayerStub.new()
	stub.add_to_group("player")
	root.add_child(stub)
	var dp: Node = load("res://scenes/ui/dev_panel.tscn").instantiate()
	root.add_child(dp)
	await process_frame
	await process_frame
	var bt = dp.build_tab

	# ---- I1: clique fora da busca solta o foco e despausa.
	paused = false
	bt.search.grab_focus()
	check(bt.search.has_focus() and paused, "busca focada pausa")
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = bt.search.get_global_rect().end + Vector2(300, 300)
	dp._input(ev)
	await process_frame
	check(not bt.search.has_focus() and not paused, "clique fora solta foco e despausa")
	bt.search.grab_focus()
	ev.position = bt.search.get_global_rect().get_center()
	dp._input(ev)
	check(bt.search.has_focus(), "clique dentro mantem foco")
	bt.search.release_focus()
	paused = false

	# ---- I2: linha bloqueada.
	dp.levels_fn = func() -> Dictionary: return {"fire_arrow": 2, "damage": 2}
	dp._refresh()
	var r: Control = bt.row("curse_arrow")
	check(r != null and (r.get_node("Name") as Label).text.begins_with("🔒"), "linha bloqueada tem cadeado")
	check(r.get_node("Pip1").tooltip_text != "" and r.get_node("Pip1").tooltip_text == r.get_node("Pip4").tooltip_text, "pips bloqueados tem tooltip do motivo")
	var rf: Control = bt.row("fire_arrow")
	check(not (rf.get_node("Name") as Label).text.begins_with("🔒"), "linha livre sem cadeado")
	check(rf.get_node("Pip1").tooltip_text == tr("DEV_LEVEL_DOWN_HINT") and rf.get_node("Pip2").tooltip_text == tr("DEV_LEVEL_DOWN_HINT"), "pips <= nivel atual avisam reinicio")
	check(rf.get_node("Pip3").tooltip_text == "", "pip acima do nivel sem aviso")
	var rd: Control = bt.row("damage")
	check(rd.get_node("Minus").tooltip_text == tr("DEV_LEVEL_DOWN_HINT"), "'-' avisa reinicio")
	var ra: Control = bt.row("leno")
	check(ra != null, "linha de aliado existe")

	# ---- M1: set_filter sincroniza chips.
	bt.set_filter("elemental")
	check(bt._chips["elemental"].button_pressed and not bt._chips[""].button_pressed, "set_filter marca chip e desmarca os outros")
	bt.set_filter("")
	check(bt._chips[""].button_pressed and not bt._chips["elemental"].button_pressed, "set_filter volta ao Todos")

	# ---- I4: upgrade_applied dispara refresh (coalescido).
	var calls: Array = [0]
	dp.levels_fn = func() -> Dictionary:
		calls[0] += 1
		return {"damage": 1}
	stub.apply_upgrade("damage")
	stub.apply_upgrade("damage")
	check(calls[0] == 0, "refresh e deferred")
	await process_frame
	check(calls[0] == 1, "dois upgrades no frame = 1 refresh (%d)" % calls[0])
	calls[0] = 0
	dp._set_panel_visible(false)
	dp._set_panel_visible(true)
	check(calls[0] == 1, "mostrar o painel atualiza")

	# ---- I3: painel some com a loja.
	var shop := Control.new()
	shop.scene_file_path = "res://scenes/ui/wave_shop.tscn"
	check(dp.panel.visible, "painel visivel antes da loja")
	root.add_child(shop)
	check(not dp.panel.visible and not dp.toggle_btn.visible, "painel e toggle somem com a loja")
	root.remove_child(shop)
	check(dp.panel.visible and not dp.toggle_btn.visible, "painel volta apos a loja")
	dp._set_panel_visible(false)
	root.add_child(shop)
	root.remove_child(shop)
	check(not dp.panel.visible and dp.toggle_btn.visible, "painel escondido continua escondido apos a loja")
	shop.free()

	# ---- M3: roleta nao cria combo com tide_arrow.
	var tide := PlayerStub.new()
	tide.counts = {"tide_arrow": 2}
	tide.add_to_group("player")
	root.add_child(tide)
	stub.remove_from_group("player")
	root.get_node("GameState").dev_force_roulette_next_shop = false
	var scn := Node2D.new()
	root.add_child(scn)
	current_scene = scn
	load("res://scripts/ui/dev/dev_actions.gd").open_shop_roulette(self)
	check(int(tide.counts.get("fire_arrow", 0)) == 0, "roleta nao da fogo se ja tem tide_arrow")
	root.get_node("GameState").dev_force_roulette_next_shop = false

	dp.free()
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
