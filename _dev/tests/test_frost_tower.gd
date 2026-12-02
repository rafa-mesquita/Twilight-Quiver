extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_enemy(world: Node, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 100.0\nvar taken: float = 0.0\nvar speed: float = 50.0\nfunc take_damage(a: float) -> void:\n\thp -= a\n\ttaken += a\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.add_to_group("enemy")
	world.add_child(e)
	e.global_position = pos
	return e

func has_child_of(node: Node, cls: Variant) -> bool:
	for c in node.get_children():
		if is_instance_of(c, cls):
			return true
	return false

func crystals(world: Node) -> Array:
	var out: Array = []
	for ch in world.get_children():
		if ch.has_method("_hit") and not ch.is_queued_for_deletion():
			out.append(ch)
	return out

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	var crystal_scene: PackedScene = load("res://scenes/world/structures/frost_crystal.tscn")
	var e := make_enemy(world, Vector2(100, 0))
	for i in 2:
		var c: Node2D = crystal_scene.instantiate()
		c.target = e
		world.add_child(c)
		c._hit()
	check(is_equal_approx(e.taken, 6.0), "2 cristais = 6 de dano (pouco dano, foco no slow)")
	var areas: Array = []
	for ch in world.get_children():
		if ch.get_script() != null and String(ch.get_script().resource_path).ends_with("ice_slow_area.gd"):
			areas.append(ch)
	check(areas.size() == 2 and not areas[0].is_enemy_source and is_equal_approx(areas[0].slow_multiplier, 0.6), "cada acerto deixa lentidao no chao (area da Flecha de Gelo nv2)")
	check(has_child_of(e, SlowDebuff), "aplica lentidao")
	check(not has_child_of(e, FreezeDebuff), "2 acertos ainda nao congelam")
	var c3: Node2D = crystal_scene.instantiate()
	c3.target = e
	world.add_child(c3)
	c3._hit()
	await process_frame
	check(has_child_of(e, FreezeDebuff), "3o acerto congela")
	var fz: FreezeDebuff = null
	for ch in e.get_children():
		if ch is FreezeDebuff:
			fz = ch
	fz._remaining = 0.5
	var c4: Node2D = crystal_scene.instantiate()
	c4.target = e
	world.add_child(c4)
	c4._freeze(e)
	check(fz._remaining <= 0.5, "congelamento existente nao e renovado")
	var boss := make_enemy(world, Vector2(0, 100))
	boss.add_to_group("cc_immune")
	for i in 3:
		var cb: Node2D = crystal_scene.instantiate()
		cb.target = boss
		world.add_child(cb)
		cb._hit()
	await process_frame
	check(not has_child_of(boss, FreezeDebuff), "cc_immune nao congela")
	var e2 := make_enemy(world, Vector2(0, -100))
	var sd := SlowDebuff.new()
	sd.duration = 0.2
	sd.slow_factor = 0.6
	e2.add_child(sd)
	await process_frame
	for i in 3:
		var c2: Node2D = crystal_scene.instantiate()
		c2.target = e2
		c2.slow_duration = 0.1
		world.add_child(c2)
		c2._hit()
	await process_frame
	check(sd._remaining >= 1.5, "lentidao dura mais que o congelamento")
	var tower: Node2D = load("res://scenes/world/structures/frost_tower.tscn").instantiate()
	world.add_child(tower)
	tower.global_position = Vector2(60, 0)
	await process_frame
	var before: int = world.get_child_count()
	tower._structure_process(5.0)
	check(world.get_child_count() == before + 1, "torre dispara um cristal quando tem alvo")
	check(tower.shot_interval == 3.0 and tower.crystal_freeze_hits == 4 and tower.max_hp == 220.0, "L1: 3s/4 acertos/220 vida")
	for en in get_nodes_in_group("enemy"):
		en.queue_free()
	for cr in crystals(world):
		cr.queue_free()
	await process_frame
	tower.set_level(3)
	check(tower.crystal_damage == 4.0 and tower.targets == 2, "L3: dano 4, 2 alvos")
	make_enemy(world, Vector2(100, 0))
	tower._cd = 0.0
	tower._structure_process(0.016)
	check(crystals(world).size() == 1, "L3 com 1 inimigo: 1 cristal")
	for cr in crystals(world):
		cr.queue_free()
	await process_frame
	make_enemy(world, Vector2(120, 0))
	tower._cd = 0.0
	tower._structure_process(0.016)
	var cs: Array = crystals(world)
	check(cs.size() == 2, "L3 com 2 inimigos: 2 cristais")
	check(cs.size() == 2 and cs[0].target != cs[1].target and is_equal_approx(cs[0].damage, 4.0), "alvos diferentes, dano 4")
	quit(1 if failures > 0 else 0)
