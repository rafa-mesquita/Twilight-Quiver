extends SceneTree

# Regressão: a RepulsorWave aplica o efeito no _ready (dentro do add_child), então a
# posição precisa estar setada ANTES do add_child. Spawna pelo caminho real da flecha.

var failures: int = 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)

func _mk(pos: Vector2) -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar hp: float = 100.0\nvar current_target = null\nvar kb = null\nvar taken: float = 0.0\nfunc apply_knockback(d, s):\n\tkb = d\nfunc take_damage(d, a = null, b = null, c = null):\n\ttaken += d\n"
	s.reload()
	var e := Node2D.new()
	e.set_script(s)
	e.position = pos
	e.add_to_group("enemy")
	return e

func _initialize() -> void:
	var world := Node2D.new()
	world.add_to_group("world")
	root.add_child(world)
	current_scene = world
	await process_frame

	var at_impact := _mk(Vector2(520, 0))
	world.add_child(at_impact)
	var at_origin := _mk(Vector2(10, 0))
	world.add_child(at_origin)

	var arrow: Node2D = load("res://scenes/skills/arrow.tscn").instantiate()
	arrow.position = Vector2(500, 0)
	world.add_child(arrow)
	arrow.is_repulsor = true
	arrow.repulsor_radius = 45.0
	arrow.repulsor_strength = 190.0
	arrow.repulsor_damage = 10.0
	arrow.repulsor_origin = Vector2(400, 0)
	arrow._spawn_repulsor_wave()
	check(at_impact.kb != null, "inimigo no ponto de impacto foi empurrado")
	check(at_impact.taken == 10.0, "inimigo no ponto de impacto tomou dano")
	check(at_origin.kb == null, "inimigo perto de (0,0) NAO foi empurrado")
	check(at_origin.taken == 0.0, "inimigo perto de (0,0) NAO tomou dano")

	# Source liberado não pode abortar o spawn.
	var e2 := _mk(Vector2(520, 100))
	world.add_child(e2)
	var arrow2: Node2D = load("res://scenes/skills/arrow.tscn").instantiate()
	arrow2.position = Vector2(500, 100)
	world.add_child(arrow2)
	var fake := Node.new()
	arrow2.source = fake
	fake.free()
	arrow2.is_repulsor = true
	arrow2.repulsor_radius = 45.0
	arrow2.repulsor_strength = 190.0
	arrow2.repulsor_damage = 10.0
	arrow2.repulsor_origin = Vector2(400, 100)
	var before := world.get_child_count()
	arrow2._spawn_repulsor_wave()
	check(world.get_child_count() > before, "source liberado: a onda entrou na arvore")
	check(e2.kb != null and e2.taken == 10.0, "source liberado: empurrao e dano acontecem")

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
