extends SceneTree

# Escudo de Água (Maré L3): além do dano, bloqueia stun (vinhas/parede de espinhos
# da Duskrose) e o tiro da Duskrose bloqueado não toca o som de golpe.

var failures: int = 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _count_audio(world: Node) -> int:
	var n: int = 0
	for c in world.get_children():
		if c is AudioStreamPlayer2D:
			n += 1
	return n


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

	# Stun com escudo ativo: não pega.
	p._tide_shield_active_remaining = 4.0
	p.apply_stun(2.0)
	check(is_equal_approx(p._stun_remaining, 0.0), "stun não pega com escudo de água ativo")
	# Sem escudo: pega normal.
	p._tide_shield_active_remaining = 0.0
	p.apply_stun(2.0)
	check(is_equal_approx(p._stun_remaining, 2.0), "stun pega sem escudo")
	p._stun_remaining = 0.0

	# Tiro da Duskrose bloqueado pelo escudo: sem som de golpe, sem dano.
	var proj_scene: PackedScene = load("res://scenes/effects/duskrose_projectile.tscn")
	p._tide_shield_active_remaining = 4.0
	var hp0: float = p.hp
	var proj: Node = proj_scene.instantiate()
	world.add_child(proj)
	var before: int = _count_audio(world)
	proj._on_body_entered(p)
	await process_frame
	check(is_equal_approx(p.hp, hp0), "tiro bloqueado não tira vida")
	check(_count_audio(world) == before, "tiro bloqueado não toca som de golpe")

	# Sem escudo: dano entra e o som toca.
	p._tide_shield_active_remaining = 0.0
	var proj2: Node = proj_scene.instantiate()
	world.add_child(proj2)
	before = _count_audio(world)
	proj2._on_body_entered(p)
	await process_frame
	check(p.hp < hp0, "tiro sem escudo tira vida")
	check(_count_audio(world) == before + 1, "tiro sem escudo toca som de golpe")

	print("FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
