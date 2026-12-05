extends SceneTree


class DamageTarget extends Node2D:
	var hits: Array[float] = []

	func take_damage(amount: float) -> void:
		hits.append(amount)


const IMPACT_SCRIPT := "res://scripts/effects/fenda_landing_impact.gd"
var failures: int = 0


func _initialize() -> void:
	create_timer(10.0).timeout.connect(func() -> void:
		check(false, "watchdog")
		quit(1)
	)
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame

	var player = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.critical_chance_level = 0

	player.apply_upgrade("dash")
	start_dash(player, Vector2(0, 80))
	await finish_dash(player)
	check(find_impacts(world).is_empty(), "L1 comum chega sem explosão")

	player.apply_upgrade("dash")
	var start := Vector2(80, 80)
	var at_start := target_at(world, start)
	var inside := target_at(world, start + Vector2(45, 30))
	var outside := target_at(world, start + Vector2(45, 36))
	var shielded := target_at(world, start + Vector2(45, 0))
	shielded.add_to_group("boss_shielded")
	start_dash(player, start)
	await create_timer(0.1).timeout
	check(player._is_dashing and find_impacts(world).is_empty(), "nenhuma explosão durante o dash")
	check(world.get_children().all(func(node): return not node is Area2D), "nenhum segmento no trajeto")
	check(at_start.hits.is_empty() and inside.hits.is_empty(), "nenhum dano antes da chegada")

	await finish_dash(player)
	var impacts := find_impacts(world)
	check(impacts.size() == 1, "L2 gera uma única explosão")
	if impacts.size() == 1:
		check(impacts[0].global_position.is_equal_approx(player.global_position),
			"explosão centrada onde o jogador realmente parou")
		check(is_equal_approx(impacts[0].radius, 35.0), "efeito violeta com alcance de 35 px")
	check(inside.hits == [25.0], "L2 acerta uma vez com 25 de dano")
	check(at_start.hits.is_empty(), "o início do dash fica fora da explosão")
	check(outside.hits.is_empty(), "alvo além de 35 px fica sem dano")
	check(shielded.hits.is_empty(), "explosão respeita o escudo de chefe")

	await create_timer(0.65).timeout
	check(find_impacts(world).is_empty() and inside.hits == [25.0], "explosão termina sem dano periódico")

	var wall := StaticBody2D.new()
	wall.collision_layer = 2
	wall.position = Vector2(170, 160)
	var wall_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(4, 100)
	wall_shape.shape = rectangle
	wall.add_child(wall_shape)
	world.add_child(wall)
	await physics_frame

	var by_wall := target_at(world, Vector2(160, 160))
	var beyond_wall := target_at(world, Vector2(200, 160))
	start_dash(player, Vector2(150, 160))
	await finish_dash(player)
	impacts = find_impacts(world)
	check(player.global_position.x < wall.position.x and impacts.size() == 1
		and impacts[0].global_position.is_equal_approx(player.global_position),
		"parede desloca a explosão para o ponto em que o dash parou")
	check(by_wall.hits == [25.0] and beyond_wall.hits.is_empty(), "alcance é medido a partir da chegada real")
	await create_timer(0.45).timeout

	player.dev_set_diamond_upgrade("dash")
	player.dash_level = 0
	player.apply_upgrade("dash")
	check(is_equal_approx(player.dash_cooldown, 4.41), "Diamante reduz em 30% a recarga do L1")
	var diamond_l1_target := target_at(world, Vector2(250, 80))
	start_dash(player, Vector2(210, 80))
	await finish_dash(player)
	check(find_impacts(world).size() == 1 and diamond_l1_target.hits == [25.0],
		"Diamante antecipa a explosão para o L1")

	player.apply_upgrade("dash")
	check(is_equal_approx(player.dash_cooldown, 3.71), "Diamante reduz em 30% a recarga do L2")
	var diamond_l2_target := target_at(world, Vector2(360, 80))
	start_dash(player, Vector2(320, 80))
	await finish_dash(player)
	check(diamond_l2_target.hits == [37.5], "Diamante L2 conserva o bônus de 50%")

	await create_timer(0.45).timeout
	start_dash(player, Vector2(520, 80))
	await finish_dash(player)
	impacts = find_impacts(world)
	var sounds := impacts[0].find_children("*", "AudioStreamPlayer2D", false, false) if impacts.size() == 1 else []
	check(sounds.size() == 1 and sounds[0].playing and sounds[0].bus == &"SFX",
		"chegada do dash toca um único som mesmo sem acertar inimigos")

	await create_timer(1.55).timeout
	world.queue_free()
	await process_frame
	print("FAILURES: ", failures)
	quit(int(failures > 0))


func start_dash(player, position: Vector2) -> void:
	player.global_position = position
	player.get_node("AnimatedSprite2D").flip_h = false
	player._dash_cd_remaining = 0.0
	player._try_start_dash()


func finish_dash(player) -> void:
	while player._is_dashing:
		await physics_frame


func find_impacts(world: Node2D) -> Array[Node]:
	return world.get_children().filter(func(node): return node.get_script() == load(IMPACT_SCRIPT))


func target_at(world: Node2D, center: Vector2) -> DamageTarget:
	var target := DamageTarget.new()
	# O jogo mede o centro do corpo do inimigo, 12 px acima da origem do nó.
	target.position = center + Vector2(0, 12)
	target.add_to_group("enemy")
	world.add_child(target)
	return target


func check(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ", label)
	if not condition:
		failures += 1
