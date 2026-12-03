extends SceneTree

# Bug: a flecha guardava a posição do player NO DISPARO (repulsor_origin) e a onda
# empurrava a partir dali. No ricochete o impacto demora; se o player andou, o
# inimigo entre a posição antiga e a atual era jogado PRO LADO do player.
# A onda tem que empurrar pra longe de onde o player está NO IMPACTO.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _mk(pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 100.0\nvar current_target = null\nvar kb = null\nfunc apply_knockback(d, s):\n\tkb = d\nfunc take_damage(d, a = null, b = null, c = null):\n\tpass\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.position = pos
	e.add_to_group("enemy")
	return e


func _arrow_at(world: Node2D, pos: Vector2, origin: Vector2) -> Node2D:
	var arrow: Node2D = load("res://scenes/skills/arrow.tscn").instantiate()
	arrow.position = pos
	world.add_child(arrow)
	arrow.is_repulsor = true
	arrow.repulsor_radius = 45.0
	arrow.repulsor_strength = 190.0
	arrow.repulsor_damage = 0.0
	arrow.repulsor_origin = origin
	return arrow


func _initialize() -> void:
	create_timer(20.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame

	# Player atirou em (400,0) e andou pra (700,0). Macaco ficou no meio, em (550,0),
	# atrás do player agora. Empurrar a partir de (400,0) jogaria ele pra +x (pro player).
	var player := Node2D.new()
	player.add_to_group("player")
	player.position = Vector2(700, 0)
	world.add_child(player)
	var monkey := _mk(Vector2(550, 0))
	world.add_child(monkey)
	_arrow_at(world, Vector2(555, 0), Vector2(400, 0))._spawn_repulsor_wave()
	check(monkey.kb != null, "macaco foi empurrado")
	check(monkey.kb != null and monkey.kb.x < 0.0,
		"macaco vai pra longe do player atual, não pro lado dele (dir=%s)" % [monkey.kb])

	# Sem player na árvore (morreu): cai na origem do disparo, sem quebrar.
	player.remove_from_group("player")
	var e2 := _mk(Vector2(550, 200))
	world.add_child(e2)
	_arrow_at(world, Vector2(555, 200), Vector2(400, 200))._spawn_repulsor_wave()
	check(e2.kb != null and e2.kb.x > 0.0, "sem player: usa a origem do disparo")

	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
