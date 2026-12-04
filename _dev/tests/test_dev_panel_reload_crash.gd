extends SceneTree

# Regressão: baixar nível no DevPanel recarrega a cena (tira o painel da árvore
# na hora) e o request_level seguia pro _refresh() -> get_tree() null ->
# tree.get_first_node_in_group(...) em null. No editor é só SCRIPT ERROR; no
# build exportado (release) fecha o jogo.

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
		g.pending_respawn_upgrades = {}


func _find_panel() -> Node:
	if current_scene == null:
		return null
	return current_scene.get_node_or_null("DevPanel")


func _run() -> void:
	await process_frame
	await process_frame
	var gs: Node = root.get_node("/root/GameState")
	var actions = load("res://scripts/ui/dev/dev_actions.gd")
	_restore()
	gs.dev_mode = true
	change_scene_to_file("res://scenes/main.tscn")
	var panel: Node = null
	for i in 180:
		await process_frame
		panel = _find_panel()
		if panel != null and actions.player(self) != null:
			break
	check(panel != null, "DevPanel apareceu")
	if panel == null:
		_restore()
		print("FAILURES: ", failures)
		quit(1)
		return
	await process_frame

	panel.request_level("attack_speed", 2)
	check(int(actions.levels(self).get("attack_speed", 0)) == 2, "attack_speed == 2")

	# levels_fn real, mas registra se foi chamado com o painel FORA da árvore
	# (é quando o get_tree() dele vira null).
	var calls_outside: Array[int] = [0]
	var p: Node = panel
	panel.levels_fn = func() -> Dictionary:
		if not p.is_inside_tree():
			calls_outside[0] += 1
			return {}
		return actions.levels(p.get_tree())

	# reload_fn padrão (reload_current_scene de verdade).
	panel.request_level("attack_speed", 1)
	check(not panel.is_inside_tree(), "reload tirou o painel da árvore")
	check(calls_outside[0] == 0, "request_level não atualiza o painel depois do reload (%d chamadas fora da árvore)" % calls_outside[0])

	# Trava direta: _refresh() fora da árvore não faz nada.
	panel._refresh()
	check(calls_outside[0] == 0, "_refresh() fora da árvore não roda (%d)" % calls_outside[0])

	# A run nova volta com o nível baixado.
	var ok: bool = false
	for i in 180:
		await process_frame
		var np: Node = _find_panel()
		if np != null and np != panel and actions.player(self) != null \
				and int(actions.levels(self).get("attack_speed", 0)) == 1:
			ok = true
			break
	check(ok, "run recarregada com attack_speed == 1")

	_restore()
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
