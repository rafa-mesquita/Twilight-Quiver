extends SceneTree

# Repulsor: níveis no player + repasse pra flecha.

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
	var p: Node2D = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(p)
	await process_frame
	await process_frame

	check(p.get_upgrade_count("repulsor") == 0, "começa em 0")
	p.apply_upgrade("repulsor")
	check(p.get_upgrade_count("repulsor") == 1, "x1 -> 1")
	for i in 4:
		p.apply_upgrade("repulsor")
	check(p.get_upgrade_count("repulsor") == 4, "x5 -> teto 4")

	var radii: Array = [45.0, 45.0, 60.0, 60.0]
	var strengths: Array = [190.0, 240.0, 240.0, 270.0]
	var dmg_plain: Array = [0.0, 0.0, 10.0, 20.0]
	var dmg_diamond: Array = [0.0, 10.0, 10.0, 25.0]
	p.damage_upgrades = 0
	for lvl in range(1, 5):
		p.repulsor_level = lvl
		check(is_equal_approx(p._repulsor_radius(), radii[lvl - 1]), "L%d raio" % lvl)
		check(is_equal_approx(p._repulsor_strength(), strengths[lvl - 1]), "L%d força" % lvl)
		p._diamond_upgrade_id = ""
		check(is_equal_approx(p._repulsor_damage(), dmg_plain[lvl - 1]), "L%d dano (%s)" % [lvl, p._repulsor_damage()])
		p._diamond_upgrade_id = "repulsor"
		check(is_equal_approx(p._repulsor_damage(), dmg_diamond[lvl - 1]), "L%d dano diamante (%s)" % [lvl, p._repulsor_damage()])
	p._diamond_upgrade_id = ""

	# Cadência: mesma lógica do _release_arrow (helper compartilhado).
	p.repulsor_level = 1
	p.reset_repulsor_counter()
	var fires: Array = []
	for n in range(1, 8):
		if p._consume_repulsor_shot():
			fires.append(n)
	check(fires == [3, 6], "L1 dispara no 3º e 6º (%s)" % str(fires))
	p.repulsor_level = 2
	p.reset_repulsor_counter()
	fires = []
	for n in range(1, 7):
		if p._consume_repulsor_shot():
			fires.append(n)
	check(fires == [2, 4, 6], "L2 dispara a cada 2 (%s)" % str(fires))

	p._repulsor_shot_counter = 1
	p.reset_repulsor_counter()
	check(p._repulsor_shot_counter == 0, "reset zera o contador")

	# Flecha
	p.repulsor_level = 3
	p.global_position = Vector2(100, 50)
	p._spawn_arrow(Vector2.RIGHT, 1.0, false, false, true, false, false, Vector2.INF, "", false, true)
	await process_frame
	var found: Node = null
	for c in world.get_children():
		if "is_repulsor" in c and c.is_repulsor:
			found = c
	check(found != null, "flecha com is_repulsor criada")
	if found != null:
		check(is_equal_approx(found.repulsor_radius, 60.0), "flecha raio 60")
		check(is_equal_approx(found.repulsor_strength, 240.0), "flecha força 240")
		check(is_equal_approx(found.repulsor_damage, 10.0), "flecha dano 10")
		check(found.repulsor_origin == p.global_position, "flecha origin = player")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
