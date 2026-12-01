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
	fountain._structure_process(1.0)
	check(is_equal_approx(player.healed, 2.0), "player dentro cura 2/s")
	check(is_equal_approx(pet.healed, 4.0), "pet dentro cura 4/s")
	check(is_equal_approx(far_pet.healed, 0.0), "fora da area nao cura")
	wm.wave_active = false
	fountain._structure_process(1.0)
	check(is_equal_approx(player.healed, 2.0), "fora da wave nao cura")
	check(fountain.get_node_or_null("AreaRing") != null, "tem anel de area")
	quit(1 if failures > 0 else 0)
