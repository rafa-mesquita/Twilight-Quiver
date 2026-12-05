extends SceneTree


class DamageTarget extends Node2D:
	var hits: Array[float] = []

	func take_damage(amount: float) -> void:
		hits.append(amount)


var failures: int = 0


func _initialize() -> void:
	create_timer(10.0).timeout.connect(func() -> void:
		check(false, "watchdog")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame

	var player = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.fenda_level = 2
	player.critical_chance_level = 0

	var start := Vector2(80, 100)
	var landing := Vector2(240, 100)
	var on_cut := target_at(world, Vector2(160, 126))
	var outside_cut := target_at(world, Vector2(160, 127))
	var on_impact_rim := target_at(world, landing + Vector2(0, 35))
	var beyond_landing := target_at(world, landing + Vector2(34, 0))
	var outside_impact := target_at(world, landing + Vector2(0, 36))
	var overlap := target_at(world, landing)

	player._fenda_cut(start, landing)
	await create_timer(0.6).timeout
	check(on_cut.hits == [25.0] and outside_cut.hits.is_empty(), "Fenda normal mantém o limite de 26 px no corte")
	check(on_impact_rim.hits.is_empty() and beyond_landing.hits.is_empty() and overlap.hits == [25.0],
		"Fenda normal só causa o dano do corte no destino")
	on_cut.hits.clear()
	overlap.hits.clear()

	player.dev_set_diamond_upgrade("fenda")
	player._fenda_cut(start, landing)
	await create_timer(0.25).timeout
	check(on_cut.hits.is_empty() and overlap.hits.is_empty() and on_impact_rim.hits.is_empty(),
		"dano continua sincronizado com o fim do corte")
	await create_timer(0.35).timeout
	check(on_cut.hits == [30.0] and outside_cut.hits.is_empty(), "Diamante também mantém o limite de 26 px no corte")
	check(on_impact_rim.hits == [30.0] and beyond_landing.hits == [30.0], "impacto do Diamante alcança 35 px no pouso")
	check(outside_impact.hits.is_empty(), "impacto do Diamante não alcança 36 px")
	check(overlap.hits == [30.0, 30.0], "corte e impacto mantêm os dois acertos na sobreposição")

	# Aguarda os players de áudio do corte e do impacto saírem da árvore.
	await create_timer(1.5).timeout
	world.queue_free()
	await process_frame
	print("FAILURES: ", failures)
	quit(int(failures > 0))


func target_at(world: Node2D, center: Vector2) -> DamageTarget:
	var target := DamageTarget.new()
	# O jogo usa o centro do corpo do inimigo, 12 px acima da origem do nó.
	target.position = center + Vector2(0, 12)
	target.add_to_group("enemy")
	world.add_child(target)
	return target


func check(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ", label)
	if not condition:
		failures += 1
