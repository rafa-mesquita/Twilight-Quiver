extends SceneTree

# Cadeia de Raios: o primeiro alvo da flecha sempre leva +5 de dano de raio,
# mesmo quando a cadeia não dispara (alvo sozinho).

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)

func make_enemy(world: Node, pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 100.0\nvar taken: float = 0.0\nfunc take_damage(a: float) -> void:\n\thp -= a\n\ttaken += a\n"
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
	await process_frame
	var lone := make_enemy(world, Vector2(0, 0))
	var arrow: Node = load("res://scenes/skills/arrow.tscn").instantiate()
	arrow.chain_count = 1
	arrow.chain_dmg_pct = 0.3
	world.add_child(arrow)
	arrow._proc_chain_lightning(lone)
	check(is_equal_approx(lone.taken, 5.0), "alvo sozinho: +5 de raio mesmo sem cadeia (veio %s)" % lone.taken)
	var second := make_enemy(world, Vector2(2000, 0))
	arrow._proc_chain_lightning(second)
	check(is_equal_approx(second.taken, 0.0), "so o primeiro alvo da flecha ganha o bonus (perfuracao nao)")
	var plain: Node = load("res://scenes/skills/arrow.tscn").instantiate()
	world.add_child(plain)
	var e3 := make_enemy(world, Vector2(4000, 0))
	plain._proc_chain_lightning(e3)
	check(is_equal_approx(e3.taken, 0.0), "sem Cadeia de Raios: sem bonus")
	quit(1 if failures > 0 else 0)
