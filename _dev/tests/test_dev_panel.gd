extends SceneTree

# Casca do painel de dev: abas, contagem de botoes, pausa na busca, Z, fluxo de nivel.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _count_buttons(n: Node) -> int:
	var c: int = 1 if n is BaseButton else 0
	for ch in n.get_children():
		c += _count_buttons(ch)
	return c


class FireStub extends Node:
	var fire_trail_variant: String = ""
	var lvl: int = 2

	func get_upgrade_count(_id: String) -> int:
		return lvl


func _make() -> Node:
	var dp: Node = load("res://scenes/ui/dev_panel.tscn").instantiate()
	root.add_child(dp)
	await process_frame
	await process_frame
	return dp


func _initialize() -> void:
	await process_frame
	await process_frame
	var dp: Node = await _make()

	check(dp.tabs.tab_count == 5 and dp.pages.size() == 5, "5 abas e 5 paginas")
	check(_count_buttons(dp.pages[1]) >= 3 + 9 + 1, "Inimigos >= 13 botoes (%d)" % _count_buttons(dp.pages[1]))
	check(_count_buttons(dp.pages[2]) >= 6, "Waves >= 6 botoes (%d)" % _count_buttons(dp.pages[2]))
	check(_count_buttons(dp.pages[3]) >= 2 + 2 + 5 + 3, "Mundo >= 12 botoes (%d)" % _count_buttons(dp.pages[3]))
	check(_count_buttons(dp.pages[4]) >= 7, "Avancado >= 7 botoes (%d)" % _count_buttons(dp.pages[4]))
	check(dp.panel.mouse_filter == Control.MOUSE_FILTER_STOP, "panel mouse STOP")
	check(dp.toggle_btn.mouse_filter == Control.MOUSE_FILTER_STOP and not dp.toggle_btn.visible, "toggle STOP e escondido")

	# Pausa na busca.
	paused = false
	dp.build_tab.search.focus_entered.emit()
	check(paused == true, "foco na busca pausa")
	dp.build_tab.search.focus_exited.emit()
	check(paused == false, "perder foco despausa")
	paused = true
	dp.build_tab.search.focus_entered.emit()
	dp.build_tab.search.focus_exited.emit()
	check(paused == true, "nao despausa pausa alheia")
	paused = false

	# Z.
	dp._last_upgrade_id = "damage"
	dp.build_tab.search.grab_focus()
	check(dp.build_tab.search.has_focus() and dp._z_enabled() == false, "Z off com busca em foco")
	dp.build_tab.search.release_focus()
	paused = false
	check(dp._z_enabled() == true, "Z on sem foco")

	# Rastro do fogo.
	var stub := FireStub.new()
	dp.fire_trail_variant = "arrow_first"
	dp._post_respawn_fire_trail(stub)
	check(stub.fire_trail_variant == "arrow_first", "rastro reaplicado no nivel 2")
	var stub4 := FireStub.new()
	stub4.lvl = 4
	dp._post_respawn_fire_trail(stub4)
	check(stub4.fire_trail_variant == "", "nivel 4 intacto")
	dp.fire_trail_variant = ""

	# request_level -> troca de build.
	var cap: Array = []
	dp.reload_fn = func(snap: Dictionary) -> void: cap.append(snap)
	dp.levels_fn = func() -> Dictionary: return {"fire_arrow": 2}
	dp.ignore_rules = false
	dp.request_level("curse_arrow", 3)
	check(cap.size() == 1 and cap[0] == {"curse_arrow": 3}, "swap exclusivo -> {curse_arrow:3} (%s)" % str(cap))

	# Z em status (sem teto) e em id no maximo.
	dp.levels_fn = func() -> Dictionary: return {"damage": 3, "fire_arrow": 4}
	dp._last_upgrade_id = "damage"
	check(dp._repeat_last() == 4, "Z repete status sem teto")
	dp._last_upgrade_id = "fire_arrow"
	check(dp._repeat_last() == 0, "Z nao passa do maximo")

	# Cap de aliados: aliados da loja fora do pet_order.
	cap.clear()
	dp.pet_order.clear()
	dp.levels_fn = func() -> Dictionary: return {"leno": 1, "tilisko": 1}
	dp.ignore_rules = false
	dp.request_level("ting", 1)
	var n_allies: int = 0
	for a in ["leno", "tilisko", "ting"]:
		if cap[0].has(a):
			n_allies += 1
	check(cap.size() == 1 and cap[0].has("ting") and n_allies == 2, "swap respeita cap com aliados da loja (%s)" % str(cap))
	dp.pet_order.clear()

	# Ignorar regras: baixar um aliado nao expulsa outro.
	cap.clear()
	dp.ignore_rules = true
	dp.levels_fn = func() -> Dictionary: return {"leno": 2, "tilisko": 1, "ting": 1}
	dp.request_level("leno", 1)
	check(cap.size() == 1 and cap[0] == {"leno": 1, "tilisko": 1, "ting": 1}, "ignorar regras nao expulsa aliado (%s)" % str(cap))
	dp.ignore_rules = false
	dp.pet_order.clear()

	# Aba ativa persiste.
	dp.free()
	await process_frame
	var d0: Node = load("res://scenes/ui/dev_panel.tscn").instantiate()
	d0.active_tab = 2
	root.add_child(d0)
	await process_frame
	check(d0.tabs.current_tab == 2 and d0.pages[2].visible and not d0.pages[0].visible, "reabre na aba 2")
	d0.active_tab = 0
	d0.free()
	stub.free()
	stub4.free()

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
