extends SceneTree

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_healable(world: Node, group: String, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar healed: float = 0.0\nvar is_dead: bool = false\nfunc heal(a: float, _by_ally: bool = false) -> void:\n\thealed += a\n"
	s.reload()
	var n := Node2D.new()
	n.set_script(s)
	n.add_to_group(group)
	world.add_child(n)
	n.global_position = pos
	return n

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	var wm := Node.new()
	var wms := GDScript.new()
	wms.source_code = "extends Node\nvar wave_active: bool = true\n"
	wms.reload()
	wm.set_script(wms)
	wm.add_to_group("wave_manager")
	root.add_child(wm)
	await process_frame
	var fountain: Node2D = load("res://scenes/world/structures/healing_fountain.tscn").instantiate()
	world.add_child(fountain)
	fountain.global_position = Vector2.ZERO
	var player := make_healable(world, "player", Vector2(40, 0))
	var pet := make_healable(world, "ally", Vector2(-30, 0))
	var far_pet := make_healable(world, "ally", Vector2(300, 0))
	await process_frame
	check(is_equal_approx(fountain.heal_radius, 65.0), "L1: raio 65")
	fountain.set_level(2)
	check(is_equal_approx(fountain.heal_radius, 80.0), "L2: raio 80")
	var clock: Node2D = fountain.get_node("ChargeClock")
	fountain._structure_process(1.0)
	check(is_equal_approx(player.healed, 0.0), "carregando: ainda nao curou")
	check(clock.visible and is_equal_approx(clock._ratio, fountain._tick / 3.0) and clock._ratio > 0.3 and clock._ratio < 0.4, "relogio mostra a carga (~1/3)")
	fountain._structure_process(2.0)
	check(is_equal_approx(player.healed, 6.0), "pulso a cada 3s: player 2/s -> 6")
	check(is_equal_approx(pet.healed, 12.0), "pulso a cada 3s: pet 4/s -> 12")
	check(is_equal_approx(far_pet.healed, 0.0), "fora da area nao cura")
	check(fountain.get_node("AreaRing").is_pulsing(), "anel pulsa quando cura")
	wm.wave_active = false
	fountain._structure_process(3.0)
	check(is_equal_approx(player.healed, 6.0), "fora da wave nao cura")
	check(not clock.visible, "fora da wave: relogio some")
	check(fountain.get_node_or_null("AreaRing") != null, "tem anel de area")
	check(is_equal_approx(fountain.get_node("AreaRing").radius, 80.0), "anel acompanha o raio")
	wm.wave_active = true
	fountain.set_level(3)
	check(is_equal_approx(fountain.get_node("AreaRing").radius, 95.0), "L3: anel 95")
	var obelisk: Node2D = load("res://scenes/world/structures/lightning_obelisk.tscn").instantiate()
	world.add_child(obelisk)
	obelisk.global_position = Vector2(40, 0)
	await process_frame
	obelisk.hp = 10.0
	fountain.hp = 50.0
	fountain._heal_inside()
	check(is_equal_approx(obelisk.hp, 40.0), "L3: cura estrutura vizinha 10/s (30 por pulso)")
	check(is_equal_approx(fountain.hp, 50.0), "fonte nao se cura")
	quit(1 if failures > 0 else 0)
