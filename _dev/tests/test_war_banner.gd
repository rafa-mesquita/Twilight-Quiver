extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var ps := GDScript.new()
	ps.source_code = "extends Node2D\nvar is_dead: bool = false\nvar atk: float = 0.0\nvar dmg: float = 0.0\nvar move: float = 0.0\nfunc set_war_banner_buff(a: float, d: float, m: float = 0.0) -> void:\n\tatk = a\n\tdmg = d\n\tmove = m\n"
	ps.reload()
	var player := Node2D.new()
	player.set_script(ps)
	player.add_to_group("player")
	world.add_child(player)
	await process_frame
	var banner: Node2D = load("res://scenes/world/structures/war_banner.tscn").instantiate()
	world.add_child(banner)
	banner.global_position = Vector2.ZERO
	await process_frame
	player.global_position = Vector2(100, 0)
	banner._structure_process(0.016)
	check(is_equal_approx(player.atk, 0.0), "L1: aura 95 nao alcanca 100px")
	player.global_position = Vector2(80, 0)
	banner._structure_process(0.016)
	check(is_equal_approx(player.atk, 0.10) and is_equal_approx(player.dmg, 0.08) and is_equal_approx(player.move, 0.0), "L1 dentro da aura: +10% atk, +8% dano, sem move")
	banner.set_level(3)
	check(is_equal_approx(player.atk, 0.30) and is_equal_approx(player.dmg, 0.22) and is_equal_approx(player.move, 0.15), "L3 reenvia o buff na hora (+30/+22/+15)")
	player.global_position = Vector2(300, 0)
	banner._structure_process(0.016)
	check(is_equal_approx(player.atk, 0.0) and is_equal_approx(player.dmg, 0.0) and is_equal_approx(player.move, 0.0), "L3 sai da aura (raio 145): tudo 0")
	banner.set_level(2)
	player.global_position = Vector2(100, 0)
	banner._structure_process(0.016)
	check(is_equal_approx(player.atk, 0.20) and is_equal_approx(player.dmg, 0.15), "L2 dentro da aura: +20% atk speed e +15% dano")
	player.global_position = Vector2(200, 0)
	banner._structure_process(0.016)
	check(is_equal_approx(player.atk, 0.0) and is_equal_approx(player.dmg, 0.0), "fora da aura: sem buff")
	player.global_position = Vector2(50, 0)
	banner._structure_process(0.016)
	banner.take_damage(5000.0)
	check(is_equal_approx(player.atk, 0.0), "escombro tira o buff")
	banner.revive()
	player.global_position = Vector2(50, 0)
	banner._structure_process(0.016)
	check(is_equal_approx(player.atk, 0.20), "revive: buff volta")
	banner.queue_free()
	await process_frame
	check(is_equal_approx(player.atk, 0.0), "sair da cena tira o buff")
	quit(1 if failures > 0 else 0)
