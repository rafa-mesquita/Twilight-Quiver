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

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame
	var bar: Node2D = load("res://scenes/world/structures/thorn_barricade.tscn").instantiate()
	world.add_child(bar)
	bar.global_position = Vector2.ZERO
	await process_frame
	check(is_equal_approx(bar.max_hp, 600.0) and is_equal_approx(bar.taunt_radius, 120.0) and is_equal_approx(bar.thorn_dps, 5.0), "L1: vida 600, taunt 120, espinho 5")
	var l1_enemy := make_enemy(world, Vector2(20, 0))
	bar._structure_process(0.5)
	check(l1_enemy.get_children().filter(func(c): return c is SlowDebuff).is_empty(), "L1 sem lentidao")
	l1_enemy.queue_free()
	bar.set_level(2)
	var l2_enemy := make_enemy(world, Vector2(20, 0))
	bar._structure_process(0.5)
	check(l2_enemy.get_children().filter(func(c): return c is SlowDebuff).is_empty(), "L2 sem lentidao")
	l2_enemy.queue_free()
	check(is_equal_approx(bar.max_hp, 900.0), "vida 900")
	check(StructureTaunt.pick(self, Vector2(150, 0)) == bar, "puxa quem esta a 150px")
	check(StructureTaunt.pick(self, Vector2(200, 0)) == null, "nao puxa a 200px")
	var touching := make_enemy(world, Vector2(20, 0))
	var away := make_enemy(world, Vector2(80, 0))
	bar._structure_process(1.0)
	check(is_equal_approx(touching.taken, 8.0), "espinho: 8 de dano por segundo (2 ticks de 0,5s)")
	check(is_equal_approx(away.taken, 0.0), "espinho nao alcanca longe")
	var side := make_enemy(world, Vector2(42, 0))
	var above := make_enemy(world, Vector2(0, -40))
	bar._structure_process(1.0)
	check(is_equal_approx(side.taken, 8.0), "espinho pega quem ataca de lado (42px)")
	check(is_equal_approx(above.taken, 0.0), "espinho nao pega acima da margem")
	bar.set_level(3)
	check(is_equal_approx(bar.max_hp, 1300.0) and is_equal_approx(bar.taunt_radius, 200.0) and is_equal_approx(bar.thorn_dps, 12.0), "L3: 1300/200/12")
	var l3_enemy := make_enemy(world, Vector2(20, 0))
	bar._structure_process(0.5)
	var sl: Array = l3_enemy.get_children().filter(func(c): return c is SlowDebuff)
	check(sl.size() == 1 and is_equal_approx(sl[0].slow_factor, 0.75), "L3: espinho aplica SlowDebuff 0.75")
	bar._structure_process(0.5)
	check(l3_enemy.get_children().filter(func(c): return c is SlowDebuff).size() == 1, "L3: refresh nao duplica")
	bar.set_level(2)
	bar.take_damage(5000.0)
	check(StructureTaunt.pick(self, Vector2(10, 0)) == null, "escombro nao puxa mais")
	bar.revive()
	check(StructureTaunt.pick(self, Vector2(10, 0)) == bar, "revive volta a puxar")
	quit(1 if failures > 0 else 0)
