extends SceneTree

# Escudo da Fonte dura 8s: depois disso estoura sozinho (sem dano, sem "BLOQUEADO").
# Pegar um escudo novo depois que o anterior acabou recomeça os 8s.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog: teste travou")
		quit(1))
	root.get_node("GameState").dev_godmode = false
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world

	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	p.set_process(false)
	p.set_physics_process(false)
	await process_frame
	await process_frame

	check("FOUNTAIN_SHIELD_DURATION" in p and is_equal_approx(float(p.FOUNTAIN_SHIELD_DURATION), 8.0), "duração é 8s")
	check(p.has_method("_tick_fountain_shield"), "player tem _tick_fountain_shield")
	if not p.has_method("_tick_fountain_shield"):
		print("FAILURES: ", failures)
		quit(1)
		return

	p.hp = p.max_hp
	check(p.grant_fountain_shield(), "ganha o escudo")
	p._tick_fountain_shield(7.9)
	check(p.has_fountain_shield, "7.9s: escudo ainda ativo")
	p._tick_fountain_shield(0.2)
	check(not p.has_fountain_shield, "8.1s: escudo expirou")
	check(p._fountain_shield_bubble == null, "expirou: bolha sai")
	check(is_equal_approx(p.hp, p.max_hp), "expirou: sem dano")
	check(p._fountain_shield_blocked_frame != Engine.get_process_frames(), "expirou: não conta como bloqueio")

	# Escudo novo recomeça os 8s.
	check(p.grant_fountain_shield(), "ganha escudo de novo")
	p._tick_fountain_shield(5.0)
	check(p.has_fountain_shield, "novo escudo: 5s ainda ativo")
	p._tick_fountain_shield(3.1)
	check(not p.has_fountain_shield, "novo escudo: expira em 8s")

	# Sem escudo: tick não quebra.
	p._tick_fountain_shield(1.0)
	check(not p.has_fountain_shield, "tick sem escudo é seguro")

	# O _physics_process real chama o tick.
	var src: String = FileAccess.get_file_as_string("res://scripts/player/player.gd")
	var i: int = src.find("func _physics_process(")
	var body: String = src.substr(i, 600)
	check(body.contains("_tick_fountain_shield(delta)"), "_physics_process chama _tick_fountain_shield")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
