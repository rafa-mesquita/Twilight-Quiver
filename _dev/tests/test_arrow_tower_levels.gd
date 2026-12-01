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
	await process_frame
	var t: Node2D = load("res://scenes/world/structures/arrow_tower.tscn").instantiate()
	world.add_child(t)
	await process_frame
	check(t.timer_right.is_stopped(), "L1: muzzle direito parado")
	check(not t.timer_left.is_stopped(), "L1: muzzle esquerdo ativo")
	check(is_equal_approx(t.max_hp, 200.0), "L1: vida 200")
	check(is_equal_approx(t.damage_multiplier, 0.7), "L1: dano 0.7")
	t.set_level(2)
	check(not t.timer_right.is_stopped(), "L2: muzzle direito ativo")
	check(is_equal_approx(t.max_hp, 300.0), "L2: vida 300")
	t.set_level(1)
	check(t.timer_right.is_stopped(), "volta pro L1: muzzle direito parado")
	t.take_damage(99999.0)
	t.revive()
	check(t.timer_right.is_stopped(), "revive no L1: muzzle direito segue parado")
	t.set_level(3)
	check(is_equal_approx(t.detection_range, 220.0), "L3: alcance 220")
	check(is_equal_approx(t.muzzle_cooldown, 2.2), "L3: cooldown 2.2")
	check(is_equal_approx(t.max_hp, 400.0), "L3: vida 400")
	quit(1 if failures > 0 else 0)
