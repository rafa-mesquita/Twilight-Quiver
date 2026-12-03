extends SceneTree

# Indicador de borda (estrutura atacada / últimos inimigos) em pixel art:
# medalhão EdgeIndicator que NÃO gira (só a setinha aponta via `ang`), sem o
# texto antigo, e longe o bastante da borda pra seta caber na tela.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	create_timer(20.0).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var fwm := Node.new()
	fwm.add_to_group("wave_manager")
	world.add_child(fwm)
	var cam := Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	world.add_child(hud)
	await _frames(2)

	var ta: Control = hud.tower_alert
	check(ta.get_node_or_null("AlertLabel") == null and ta.get_node_or_null("Arrow") == null, "triângulo e texto antigos saíram")
	var edge := ta.get_node_or_null("Edge") as EdgeIndicator
	check(edge != null and edge.kind == EdgeIndicator.KIND_TOWER, "alerta de estrutura usa o medalhão com torre")

	# Torre bem à direita, fora da tela.
	var tower := Node2D.new()
	world.add_child(tower)
	var view: Vector2 = root.get_visible_rect().size
	tower.global_position = cam.get_screen_center_position() + Vector2(view.x * 2.0, 0.0)
	hud.notify_tower_attacked(tower)
	await _frames(2)
	check(ta.visible, "torre fora da tela: alerta aparece")
	check(is_zero_approx(ta.rotation), "medalhão não gira (rotation=%.2f)" % ta.rotation)
	check(edge != null and absf(edge.ang) < 0.05, "seta aponta pra direita (ang=%.2f)" % (edge.ang if edge else -1.0))
	var tip_x: float = ta.position.x + EdgeIndicator.REACH
	check(tip_x <= view.x, "ponta da seta cabe na tela (%.0f <= %.0f)" % [tip_x, view.x])

	# Torre acima: seta pra cima.
	tower.global_position = cam.get_screen_center_position() + Vector2(0.0, -view.y * 2.0)
	hud.notify_tower_attacked(tower)
	await _frames(2)
	check(edge != null and absf(edge.ang + PI / 2.0) < 0.05, "torre acima: seta pra cima (ang=%.2f)" % (edge.ang if edge else -1.0))
	check(ta.position.y - EdgeIndicator.REACH >= 0.0, "ponta de cima cabe na tela")

	# Volta pra tela: some.
	tower.global_position = cam.get_screen_center_position()
	await _frames(2)
	check(not ta.visible, "torre na tela: alerta some")

	# Últimos inimigos: medalhão com caveira, sem girar.
	var enemy := Node2D.new()
	world.add_child(enemy)
	enemy.global_position = cam.get_screen_center_position() + Vector2(-view.x * 2.0, view.y * 2.0)
	hud.update_last_enemies_indicator([enemy])
	var ind: Control = hud._last_enemy_indicators[0]
	var e_edge := ind.get_child(0) as EdgeIndicator
	check(e_edge != null and e_edge.kind == EdgeIndicator.KIND_ENEMY, "último inimigo usa medalhão com caveira")
	check(ind.visible and is_zero_approx(ind.rotation), "indicador do inimigo visível e sem girar")
	check(e_edge != null and absf(e_edge.ang - (3.0 * PI / 4.0)) < 0.35, "seta aponta pra baixo-esquerda (ang=%.2f)" % (e_edge.ang if e_edge else -1.0))
	hud.update_last_enemies_indicator([])
	check(not ind.visible, "lista vazia: esconde")

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
