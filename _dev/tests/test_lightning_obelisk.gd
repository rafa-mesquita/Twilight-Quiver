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
	var ob: Node2D = load("res://scenes/world/structures/lightning_obelisk.tscn").instantiate()
	world.add_child(ob)
	ob.global_position = Vector2.ZERO
	ob.set_level(2)
	var a := make_enemy(world, Vector2(150, 0))    # 1º alvo (dentro de 200)
	var b := make_enemy(world, Vector2(250, 0))    # salto (100 de a)
	var c := make_enemy(world, Vector2(340, 0))    # salto (90 de b)
	var d := make_enemy(world, Vector2(430, 0))    # 3º salto: não deve acontecer
	var far := make_enemy(world, Vector2(0, 600))  # fora de tudo
	await process_frame
	check(is_equal_approx(ob.max_hp, 250.0), "vida 250")
	ob._structure_process(10.0)
	check(is_equal_approx(a.taken, 20.0) and is_equal_approx(b.taken, 20.0) and is_equal_approx(c.taken, 20.0), "raio acerta 1 + 2 saltos com 20 de dano")
	check(is_equal_approx(d.taken, 0.0) and is_equal_approx(far.taken, 0.0), "nao passa de 2 saltos nem acerta longe")
	ob._structure_process(1.0)
	check(is_equal_approx(a.taken, 20.0), "respeita o intervalo de 4s")
	ob.set_level(1)
	check(is_equal_approx(ob.bolt_interval, 4.0) and ob.bolt_damage == 14.0 and ob.chain_jumps == 1 and ob.max_hp == 180.0, "L1: 4s/14/1 salto/180 vida")
	ob.set_level(3)
	check(is_equal_approx(ob.bolt_interval, 2.4) and ob.bolt_damage == 26.0 and ob.chain_jumps == 3 and ob.max_hp == 320.0, "L3: 2.4s/26/3 saltos/320 vida")
	quit(1 if failures > 0 else 0)
