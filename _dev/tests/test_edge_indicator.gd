extends SceneTree

# Indicador de borda (estrutura atacada, últimos inimigos e bosses) em pixel art:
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

	# Bosses reais, com posição controlada e sem início de combate.
	var gorilla: Node2D = load("res://scenes/enemies/mage_monkey.tscn").instantiate()
	var duskrose: Node2D = load("res://scenes/enemies/duskrose.tscn").instantiate()
	for boss in [gorilla, duskrose]:
		boss.skip_entrance_animation = true
		boss.process_mode = Node.PROCESS_MODE_DISABLED
		world.add_child(boss)
	await _frames(2)
	var center: Vector2 = cam.get_screen_center_position()
	gorilla.global_position = center + Vector2(view.x * 2.0, 32.0)
	duskrose.global_position = center + Vector2(0.0, -view.y * 2.0)
	var gorilla_edge: EdgeIndicator = hud.get_node("BossEdge_mage_monkey")
	var duskrose_edge: EdgeIndicator = hud.get_node("BossEdge_duskrose")
	await _frames(2)
	check(gorilla_edge.visible and duskrose_edge.visible, "dois bosses fora da tela aparecem sem condição de fim de wave")
	check(gorilla_edge.kind == EdgeIndicator.KIND_GORILLA and duskrose_edge.kind == EdgeIndicator.KIND_DUSKROSE, "cada boss tem seu próprio medalhão")
	check(absf(gorilla_edge.ang) < 0.05 and absf(duskrose_edge.ang + PI / 2.0) < 0.05, "as duas setas apontam pros respectivos bosses")
	hud.update_last_enemies_indicator([gorilla, enemy])
	check(not ind.visible and hud._last_enemy_indicators[1].visible, "boss sem caveira duplicada; inimigo comum continua com a dele")
	hud.update_last_enemies_indicator([])

	# Mesmo ponto na tela na raid dupla, incluindo a margem da seta.
	duskrose.global_position = gorilla.global_position + Vector2(0.0, -12.0)
	await _frames(2)
	check(gorilla_edge.visible and duskrose_edge.visible and gorilla_edge.position.distance_to(duskrose_edge.position) >= 88.0, "bosses na mesma direção têm espaço para os dois medalhões")
	check(duskrose_edge.position.x + EdgeIndicator.REACH <= view.x, "seta do segundo boss cabe na borda")

	# Os pés do gorila passaram da borda inferior, mas o corpo ainda aparece.
	gorilla.global_position = center + Vector2(0.0, view.y * 0.5 + 5.0)
	await _frames(2)
	check(not gorilla_edge.visible and duskrose_edge.visible, "boss parcialmente visível esconde só seu próprio indicador")
	gorilla.global_position += Vector2(0.0, 100.0)
	await _frames(2)
	check(gorilla_edge.visible, "indicador volta quando o corpo inteiro sai da tela")
	duskrose.queue_free()
	await _frames(2)
	check(gorilla_edge.visible and not duskrose_edge.visible, "boss removido limpa seu indicador sem afetar o outro")
	gorilla.queue_free()
	await _frames(2)
	await _check_stone_cube_edge(world, hud, cam, enemy)
	await _check_frostwisp_edge(world, hud, cam)

	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)


func _check_frostwisp_edge(world: Node2D, hud: Node, camera: Camera2D) -> void:
	var player := Node2D.new()
	player.add_to_group("player")
	world.add_child(player)
	var wisp: Node2D = load("res://scenes/allies/frostwisp.tscn").instantiate()
	wisp.attack_speed = 0.0
	wisp.attack_duration = 0.8
	world.add_child(wisp)
	var edge := hud.get_node_or_null("FrostwispEdge") as EdgeIndicator
	check(edge != null and not edge.visible, "Frostwisp fora do cast não tem indicador visível")

	var view: Vector2 = root.get_visible_rect().size
	var cast_target := Node2D.new()
	cast_target.add_to_group("enemy")
	cast_target.position = Vector2(view.x * 2.0, 0.0)
	world.add_child(cast_target)
	wisp._start_attack()
	await _frames(2)
	check(edge != null and edge.visible and edge.kind == "frostwisp", "campo ativo fora da tela mostra o medalhão da Frostwisp")
	check(edge != null and absf(edge.ang) < 0.05, "seta aponta para o campo à direita, mesmo com a ave na tela")

	hud.notify_tower_attacked(cast_target)
	await _frames(2)
	var tower_edge: Control = hud.tower_alert
	check(edge != null and edge.visible and tower_edge.visible and edge.position.distance_to(tower_edge.position) >= 87.0,
		"campo e alerta de estrutura na mesma direção têm espaço para os dois medalhões")

	camera.position.x = cast_target.position.x - view.x * 0.5 - 20.0
	camera.force_update_scroll()
	await _frames(2)
	check(edge != null and not edge.visible, "indicador some assim que parte do campo entra na tela")
	camera.position.x = 0.0
	camera.force_update_scroll()
	await _frames(2)
	check(edge != null and edge.visible, "indicador volta se o campo sair da tela antes de acabar")
	await create_timer(1.0).timeout
	check(edge != null and not edge.visible, "indicador some quando o campo expira")


func _check_stone_cube_edge(world: Node2D, hud: Node, camera: Camera2D, enemy: Node2D) -> void:
	var scene := load("res://scenes/enemies/stone_cube_enemy.tscn") as PackedScene
	var view := root.get_visible_rect().size
	var stone := scene.instantiate() as Node2D
	stone.position = Vector2(view.x, 0.0)
	stone.damage_sound = null
	world.add_child(stone)
	stone.set_physics_process(false)
	await _frames(2)
	check(_visible_stone_edges(hud).is_empty(), "Mob Pedra fora da tela não aparece antes dos dois últimos")

	hud.update_last_enemies_indicator([stone, enemy])
	var edges := _visible_stone_edges(hud)
	check(edges.size() == 1 and absf(edges[0].ang) < 0.05, "Mob Pedra entre os últimos usa medalhão próprio apontando para a direita")
	check(not hud._last_enemy_indicators[0].visible and hud._last_enemy_indicators[1].visible,
		"Mob Pedra fica sem caveira duplicada; inimigo comum mantém seu indicador")
	hud.update_last_enemies_indicator([])
	await _frames(2)
	check(_visible_stone_edges(hud).is_empty(), "limpar a lista dos últimos inimigos também esconde o Mob Pedra")

	camera.position.x = stone.position.x - view.x * 0.5 - 5.0
	camera.force_update_scroll()
	await _frames(2)
	hud.update_last_enemies_indicator([stone])
	check(_visible_stone_edges(hud).is_empty(), "parte do sprite na tela já esconde o medalhão")
	camera.position.x = 0.0
	camera.force_update_scroll()
	await _frames(2)
	hud.update_last_enemies_indicator([stone])
	check(_visible_stone_edges(hud).size() == 1, "medalhão volta quando a câmera deixa o Mob Pedra fora da tela")
	stone.position = Vector2(0.0, view.y * 0.5 + 25.0)
	await _frames(2)
	hud.update_last_enemies_indicator([stone])
	edges = _visible_stone_edges(hud)
	check(edges.size() == 1 and absf(edges[0].ang - PI * 0.5) < 0.05,
		"margem transparente do sprite na tela não esconde o medalhão apontado para baixo")
	stone.position = Vector2(view.x, 0.0)

	var second := scene.instantiate() as Node2D
	second.position = stone.position + Vector2(0.0, 20.0)
	world.add_child(second)
	second.set_physics_process(false)
	await _frames(2)
	hud.update_last_enemies_indicator([stone, second])
	edges = _visible_stone_edges(hud)
	check(edges.size() == 2 and edges[0].position.distance_to(edges[1].position) >= 87.0,
		"dois Mob Pedra na mesma direção têm medalhões separados")
	stone.take_damage(10000.0)
	await _frames(2)
	hud.update_last_enemies_indicator([second])
	check(_visible_stone_edges(hud).size() == 1, "abate fora da tela esconde só o medalhão do Mob Pedra abatido")
	CurseAllyHelper.convert_to_ally(second, false, false, false)
	await _frames(2)
	hud.update_last_enemies_indicator([second])
	check(_visible_stone_edges(hud).is_empty(), "Mob Pedra convertido em aliado não gera alerta de inimigo")


func _visible_stone_edges(hud: Node) -> Array[EdgeIndicator]:
	var edges: Array[EdgeIndicator] = []
	for child in hud.get_children():
		if child is EdgeIndicator and child.kind == "stone_cube" and child.visible:
			edges.append(child)
	return edges
